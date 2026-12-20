#pragma once

#include <QObject>
#include <QSet>
#include <QTimer>
#include <QUrl>
#include <QVariantMap>
#include <QWebEngineUrlRequestInterceptor>
#include <atomic>
#include <memory>

struct FieryFilters;

class RequestInterceptor : public QWebEngineUrlRequestInterceptor
{
    Q_OBJECT
    Q_PROPERTY(QVariantMap siteRules READ siteRules WRITE setSiteRules NOTIFY siteRulesChanged)
    Q_PROPERTY(bool doNotTrack READ doNotTrack WRITE setDoNotTrack NOTIFY doNotTrackChanged)
    Q_PROPERTY(bool adBlockEnabled READ adBlockEnabled WRITE setAdBlockEnabled NOTIFY adBlockEnabledChanged)
    Q_PROPERTY(bool automaticFilterUpdates MEMBER m_automaticFilterUpdates NOTIFY automaticFilterUpdatesChanged)
    Q_PROPERTY(bool filterListsSupported READ filterListsSupported CONSTANT)
    Q_PROPERTY(bool updatingFilters READ updatingFilters NOTIFY updatingFiltersChanged)
    Q_PROPERTY(bool httpsOnly READ httpsOnly WRITE setHttpsOnly NOTIFY httpsOnlyChanged)
    Q_PROPERTY(bool stripTrackingParams READ stripTrackingParams WRITE setStripTrackingParams NOTIFY stripTrackingParamsChanged)
    Q_PROPERTY(bool globalPrivacyControl READ globalPrivacyControl WRITE setGlobalPrivacyControl NOTIFY globalPrivacyControlChanged)
    Q_PROPERTY(bool blockAmpLinks READ blockAmpLinks WRITE setBlockAmpLinks NOTIFY blockAmpLinksChanged)

public:
    explicit RequestInterceptor(QObject *parent = nullptr);

    Q_INVOKABLE QString selectors(const QUrl &url, const QString &classes, const QString &ids) const;
    Q_INVOKABLE void attachToProfile(QObject *profile);
    void interceptRequest(QWebEngineUrlRequestInfo &info) override;

    Q_INVOKABLE QString siteKey(const QUrl &url) const;
    QVariantMap siteRules() const;
    void setSiteRules(const QVariantMap &rules);
    bool doNotTrack() const;
    void setDoNotTrack(bool enabled);

    bool adBlockEnabled() const;
    void setAdBlockEnabled(bool enabled);

    bool filterListsSupported() const;
    bool updatingFilters() const { return m_pending > 0; }
    Q_INVOKABLE void updateFiltersNow();

    bool httpsOnly() const;
    void setHttpsOnly(bool enabled);

    bool stripTrackingParams() const;
    void setStripTrackingParams(bool enabled);

    bool globalPrivacyControl() const;
    void setGlobalPrivacyControl(bool enabled);

    bool blockAmpLinks() const;
    void setBlockAmpLinks(bool enabled);

Q_SIGNALS:
    void siteRulesChanged();
    void doNotTrackChanged();
    void adBlockEnabledChanged();
    void automaticFilterUpdatesChanged();
    void updatingFiltersChanged();
    void httpsOnlyChanged();
    void stripTrackingParamsChanged();
    void globalPrivacyControlChanged();
    void blockAmpLinksChanged();

private:
    void loadBlockList();
    void filterRequest(QWebEngineUrlRequestInfo &info) const;

    std::shared_ptr<const QVariantMap> m_siteRules;
    bool m_doNotTrack = false;
    std::atomic_bool m_adBlockEnabled{false};
    bool m_automaticFilterUpdates = false;
    int m_pending = 0;
#ifdef FIERY_ADBLOCK
    void refreshFilters(bool force);
    void compileFilters();
    QTimer m_refresh;
    bool m_compiling = false;
    bool m_recompile = false;
    std::shared_ptr<FieryFilters> m_filters;
#endif
    bool m_httpsOnly = false;
    bool m_stripTrackingParams = false;
    bool m_globalPrivacyControl = false;
    bool m_blockAmpLinks = false;
    QSet<QString> m_blockedHosts;
};
