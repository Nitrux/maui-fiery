#include "requestinterceptor.h"

#include <QWebEngineUrlRequestInfo>
#include <QStandardPaths>
#include <QFile>
#include <QTextStream>
#include <QUrl>
#include <QUrlQuery>
#include <QDebug>
#include <QQuickWebEngineProfile>
#include <QPointer>
#ifdef FIERY_ADBLOCK
#include <QtConcurrent/qtconcurrentrun.h>
#include <QDateTime>
#include <QFileInfo>
#include <QFutureWatcher>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QDir>
#include <QSaveFile>

extern "C" {
FieryFilters *fiery_filters_new(const char *);
void fiery_filters_free(FieryFilters *);
bool fiery_block(const FieryFilters *, const char *, const char *, const char *, const char *);
char *fiery_selectors(const FieryFilters *, const char *, const char *, const char *);
void fiery_selectors_free(char *);
}

static const char *filterType(QWebEngineUrlRequestInfo::ResourceType type)
{
    using T = QWebEngineUrlRequestInfo;
    switch (type) {
    case T::ResourceTypeSubFrame: return "subdocument";
    case T::ResourceTypeStylesheet: return "stylesheet";
    case T::ResourceTypeScript:
    case T::ResourceTypeWorker:
    case T::ResourceTypeSharedWorker:
    case T::ResourceTypeServiceWorker: return "script";
    case T::ResourceTypeImage:
    case T::ResourceTypeFavicon: return "image";
    case T::ResourceTypeFontResource: return "font";
    case T::ResourceTypeMedia: return "media";
    case T::ResourceTypeObject: return "object";
    case T::ResourceTypeXhr: return "xmlhttprequest";
    case T::ResourceTypePing: return "ping";
    case T::ResourceTypeWebSocket: return "websocket";
    default: return "other";
    }
}
#endif

static const QSet<QString> TRACKING_PARAMS = {
    // Google Analytics / UTM
    "utm_source", "utm_medium", "utm_campaign", "utm_term", "utm_content", "utm_id",
    // Google Ads
    "gclid", "gclsrc", "dclid",
    // Google Analytics client ID (appended by gtag.js)
    "_ga", "_gl",
    // Facebook
    "fbclid", "fb_action_ids", "fb_action_types",
    // Instagram
    "igshid",
    // Microsoft Ads
    "msclkid",
    // Yandex
    "yclid",
    // Twitter / X
    "twclid",
    // LinkedIn
    "li_fat_id",
    // Mailchimp
    "mc_eid",
    // Marketo
    "mkt_tok",
    // HubSpot
    "hsa_acc", "hsa_cam", "hsa_grp", "hsa_ad", "hsa_src", "hsa_tgt", "hsa_kw",
    "hsa_mt", "hsa_net", "hsa_ver",
};

// Built-in block list is embedded as a Qt resource (:/blocklist.txt).
// To override it, place a hosts-format file at:
//   ~/.config/fiery/blocklist.txt
// Lines starting with '#' are comments. Entries can be plain hostnames
// ("example.com") or hosts-file format ("0.0.0.0 example.com").

RequestInterceptor::RequestInterceptor(QObject *parent)
    : QWebEngineUrlRequestInterceptor(parent)
{
    loadBlockList();
#ifdef FIERY_ADBLOCK
    m_refresh.setInterval(std::chrono::hours(24));
    connect(&m_refresh, &QTimer::timeout, this, [this] { refreshFilters(false); });
    const auto schedule = [this] {
        if (m_adBlockEnabled && m_automaticFilterUpdates) {
            m_refresh.start();
            refreshFilters(false);
        } else {
            m_refresh.stop();
        }
    };
    connect(this, &RequestInterceptor::automaticFilterUpdatesChanged, this, schedule);
    connect(this, &RequestInterceptor::adBlockEnabledChanged, this, schedule);
#endif
}

QString RequestInterceptor::siteKey(const QUrl &url) const
{
    if ((url.scheme() != "http" && url.scheme() != "https") || url.host().isEmpty())
        return {};
    return QStringLiteral(".") + url.host().toLower();
}

QVariantMap RequestInterceptor::siteRules() const
{
    const auto rules = std::atomic_load(&m_siteRules);
    return rules ? *rules : QVariantMap{};
}

void RequestInterceptor::setSiteRules(const QVariantMap &rules)
{
    std::atomic_store(&m_siteRules, std::make_shared<const QVariantMap>(rules));
    Q_EMIT siteRulesChanged();
}

void RequestInterceptor::interceptRequest(QWebEngineUrlRequestInfo &info)
{
    const auto rules = std::atomic_load(&m_siteRules);
    const auto page = info.resourceType() == QWebEngineUrlRequestInfo::ResourceTypeMainFrame
            ? info.requestUrl() : (info.firstPartyUrl().isEmpty() ? info.initiator() : info.firstPartyUrl());
    const auto overrides = rules ? rules->value(siteKey(page)).toMap() : QVariantMap{};
    const auto agent = overrides.value("agent").toString().toLatin1();
    if (!agent.isEmpty() && !agent.contains('\r') && !agent.contains('\n') && !agent.contains('\0'))
        info.setHttpHeader("User-Agent", agent);
    if (!m_doNotTrack && !m_httpsOnly && !m_adBlockEnabled
            && !m_stripTrackingParams && !m_globalPrivacyControl && !m_blockAmpLinks)
        return;

    if (m_doNotTrack)
        info.setHttpHeader("DNT", "1");

    if (m_globalPrivacyControl)
        info.setHttpHeader("Sec-GPC", "1");

    QUrl url = info.requestUrl();

    if (m_blockAmpLinks
            && info.resourceType() == QWebEngineUrlRequestInfo::ResourceTypeMainFrame) {
        const QString host = url.host();
        const QString path = url.path();
        // Google AMP proxy: google.com/amp/s/<canonical-url>
        if ((host == QLatin1String("www.google.com") || host == QLatin1String("google.com"))
                && path.startsWith(QLatin1String("/amp/s/"))) {
            info.redirect(QUrl(QStringLiteral("https://") + path.mid(7)));
            return;
        }
        // AMP subdomain: amp.example.com → example.com
        if (host.startsWith(QLatin1String("amp."))) {
            QUrl canonical = url;
            canonical.setHost(host.mid(4));
            info.redirect(canonical);
            return;
        }
    }

    if (m_httpsOnly && url.scheme() == QLatin1String("http")) {
        url.setScheme(QStringLiteral("https"));
        info.redirect(url);
        return;
    }

    if (m_stripTrackingParams && url.hasQuery()) {
        QUrlQuery query(url);
        bool changed = false;
        for (const QString &param : TRACKING_PARAMS) {
            if (query.hasQueryItem(param)) {
                query.removeQueryItem(param);
                changed = true;
            }
        }
        if (changed) {
            url.setQuery(query);
            info.redirect(url);
            return;
        }
    }

    if (!overrides.value("allowAds").toBool())
        filterRequest(info);
}

void RequestInterceptor::filterRequest(QWebEngineUrlRequestInfo &info) const
{
    if (!m_adBlockEnabled)
        return;

    const auto url = info.requestUrl();
#ifdef FIERY_ADBLOCK
    const auto filters = std::atomic_load(&m_filters);
    if (filters && info.resourceType() != QWebEngineUrlRequestInfo::ResourceTypeMainFrame) {
        const auto site = info.firstPartyUrl().isEmpty() ? info.initiator() : info.firstPartyUrl();
        if (fiery_block(filters.get(), url.toEncoded().constData(), site.toEncoded().constData(),
                        filterType(info.resourceType()), info.requestMethod().constData())) {
            info.block(true);
            return;
        }
    }
#endif
    QString h = url.host().toLower();
    while (!h.isEmpty()) {
        if (m_blockedHosts.contains(h)) {
            info.block(true);
            return;
        }
        const int dot = h.indexOf(QLatin1Char('.'));
        if (dot < 0)
            break;
        h = h.mid(dot + 1);
    }
}

bool RequestInterceptor::doNotTrack() const { return m_doNotTrack; }

void RequestInterceptor::setDoNotTrack(bool enabled)
{
    if (m_doNotTrack == enabled)
        return;
    m_doNotTrack = enabled;
    Q_EMIT doNotTrackChanged();
}

bool RequestInterceptor::adBlockEnabled() const { return m_adBlockEnabled; }

void RequestInterceptor::setAdBlockEnabled(bool enabled)
{
    if (m_adBlockEnabled == enabled)
        return;
    m_adBlockEnabled = enabled;
#ifdef FIERY_ADBLOCK
    if (enabled)
        compileFilters();
#endif
    Q_EMIT adBlockEnabledChanged();
}

bool RequestInterceptor::filterListsSupported() const
{
#ifdef FIERY_ADBLOCK
    return true;
#else
    return false;
#endif
}

void RequestInterceptor::updateFiltersNow()
{
#ifdef FIERY_ADBLOCK
    if (m_adBlockEnabled)
        refreshFilters(true);
#endif
}

bool RequestInterceptor::httpsOnly() const { return m_httpsOnly; }

void RequestInterceptor::setHttpsOnly(bool enabled)
{
    if (m_httpsOnly == enabled) return;
    m_httpsOnly = enabled;
    Q_EMIT httpsOnlyChanged();
}

bool RequestInterceptor::stripTrackingParams() const { return m_stripTrackingParams; }

void RequestInterceptor::setStripTrackingParams(bool enabled)
{
    if (m_stripTrackingParams == enabled) return;
    m_stripTrackingParams = enabled;
    Q_EMIT stripTrackingParamsChanged();
}

bool RequestInterceptor::globalPrivacyControl() const { return m_globalPrivacyControl; }

void RequestInterceptor::setGlobalPrivacyControl(bool enabled)
{
    if (m_globalPrivacyControl == enabled) return;
    m_globalPrivacyControl = enabled;
    Q_EMIT globalPrivacyControlChanged();
}

bool RequestInterceptor::blockAmpLinks() const { return m_blockAmpLinks; }

void RequestInterceptor::setBlockAmpLinks(bool enabled)
{
    if (m_blockAmpLinks == enabled) return;
    m_blockAmpLinks = enabled;
    Q_EMIT blockAmpLinksChanged();
}

static void loadHostsFile(const QString &path, QSet<QString> &out)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
        return;

    QTextStream in(&file);
    while (!in.atEnd()) {
        const QString line = in.readLine().trimmed();
        if (line.isEmpty() || line.startsWith(QLatin1Char('#')))
            continue;
        // Support both "domain.com" and hosts-file "0.0.0.0 domain.com"
        const QStringList parts = line.split(QLatin1Char(' '), Qt::SkipEmptyParts);
        out.insert((parts.size() >= 2 ? parts.at(1) : parts.at(0)).toLower());
    }
}

void RequestInterceptor::loadBlockList()
{
    m_blockedHosts.clear();

    // User-supplied list takes precedence over the built-in resource.
    const QString userList = QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation)
                             + QStringLiteral("/blocklist.txt");
    if (QFile::exists(userList)) {
        loadHostsFile(userList, m_blockedHosts);
        return;
    }

    // Fall back to the comprehensive list embedded in the application bundle.
    loadHostsFile(QStringLiteral(":/blocklist.txt"), m_blockedHosts);
}

void RequestInterceptor::attachToProfile(QObject *profile)
{
    // Private profiles share the filter rules only, not the other request overrides.
    class PrivateFilter final : public QWebEngineUrlRequestInterceptor
    {
    public:
        PrivateFilter(RequestInterceptor *source, QObject *parent)
            : QWebEngineUrlRequestInterceptor(parent), m_source(source) {}
        void interceptRequest(QWebEngineUrlRequestInfo &info) override
        {
            if (m_source)
                m_source->filterRequest(info);
        }
    private:
        QPointer<RequestInterceptor> m_source;
    };
    if (auto *webProfile = qobject_cast<QQuickWebEngineProfile *>(profile))
        webProfile->setUrlRequestInterceptor(new PrivateFilter(this, webProfile));
}

QString RequestInterceptor::selectors(const QUrl &url, const QString &classes, const QString &ids) const
{
#ifdef FIERY_ADBLOCK
    const auto filters = std::atomic_load(&m_filters);
    if (m_adBlockEnabled && filters) {
        char *json = fiery_selectors(filters.get(), url.toEncoded().constData(),
                                     classes.toUtf8().constData(), ids.toUtf8().constData());
        const auto result = QString::fromUtf8(json);
        fiery_selectors_free(json);
        return result;
    }
#else
    Q_UNUSED(url)
    Q_UNUSED(classes)
    Q_UNUSED(ids)
#endif
    return {};
}

#ifdef FIERY_ADBLOCK
static const QStringList filterLists = {"easylist.txt", "easyprivacy.txt"};

static QDir filterDirectory()
{
    return QDir(QStandardPaths::writableLocation(QStandardPaths::CacheLocation) + "/filters");
}

void RequestInterceptor::refreshFilters(bool force)
{
    const auto dir = filterDirectory();
    if (m_pending || !dir.mkpath("."))
        return;
    auto *network = new QNetworkAccessManager(this);
    network->setTransferTimeout(30000);
    for (const auto &name : filterLists) {
        const QFileInfo file(dir.filePath(name));
        if (!force && file.exists() && file.lastModified().addDays(1) > QDateTime::currentDateTime())
            continue;
        ++m_pending;
        auto *reply = network->get(QNetworkRequest(QUrl("https://easylist.to/easylist/" + name)));
        connect(reply, &QNetworkReply::downloadProgress, reply, [reply](qint64 received, qint64 total) {
            constexpr qint64 limit = 32 * 1024 * 1024;
            if (received > limit || total > limit)
                reply->abort();
        });
        connect(reply, &QNetworkReply::finished, this, [this, network, reply, file] {
            if (m_adBlockEnabled && reply->error() == QNetworkReply::NoError
                    && reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt() == 200) {
                const auto data = reply->readAll();
                QSaveFile out(file.filePath());
                if (data.startsWith("[Adblock") && data.size() > 1024 && !data.contains('\0')
                        && out.open(QIODevice::WriteOnly) && out.write(data) == data.size())
                    out.commit();
            }
            reply->deleteLater();
            if (--m_pending == 0) {
                Q_EMIT updatingFiltersChanged();
                network->deleteLater();
                if (m_adBlockEnabled)
                    compileFilters();
            }
        });
    }
    if (m_pending)
        Q_EMIT updatingFiltersChanged();
    else
        network->deleteLater();
}

void RequestInterceptor::compileFilters()
{
    if (m_compiling) {
        m_recompile = true;
        return;
    }
    m_compiling = true;
    using Watcher = QFutureWatcher<std::shared_ptr<FieryFilters>>;
    auto *watcher = new Watcher(this);
    connect(watcher, &Watcher::finished, this, [this, watcher] {
        if (auto filters = watcher->result())
            std::atomic_store(&m_filters, std::move(filters));
        watcher->deleteLater();
        m_compiling = false;
        if (m_recompile) {
            m_recompile = false;
            compileFilters();
        }
    });
    watcher->setFuture(QtConcurrent::run([dir = filterDirectory()] {
        QByteArray rules;
        for (const auto &name : filterLists) {
            QFile file(dir.filePath(name));
            if (file.open(QIODevice::ReadOnly))
                rules += file.readAll() + '\n';
        }
        if (rules.isEmpty())
            return std::shared_ptr<FieryFilters>();
        return std::shared_ptr<FieryFilters>(fiery_filters_new(rules.constData()), fiery_filters_free);
    }));
}
#endif
