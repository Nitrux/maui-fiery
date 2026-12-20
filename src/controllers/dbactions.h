#pragma once

#include <QObject>
#include <QMap>
#include <QThread>
#include <QDebug>
#include <QCoreApplication>

#include "db/db.h"

struct UrlData
{
    QUrl url;
    QString title;

    QVariantMap toMap() const
    {
        return {{"url", url.toString()}, {"title", title}};
    }

    FMH::MODEL toModel() const
    {
        return {{FMH::MODEL_KEY::URL, url.toString()}, {FMH::MODEL_KEY::TITLE, title}};
    }
};

class DBActions : public DB
{
    Q_OBJECT
public:
    static DBActions *getInstance()
    {
        if (QThread::currentThread() != qApp->thread()) {
            qWarning() << "DBActions::getInstance() called from a non-main thread" << QThread::currentThread();
            return nullptr;
        }

        if (m_instance)
            return m_instance;

        m_instance = new DBActions(qApp);
        return m_instance;
    }

    void addToHistory(const UrlData &data);
    void addBookmark(const UrlData &data);
    void removeBookmark(const QUrl &url);
    void clearHistory();

    void urlIcon(const QUrl &url, const QString &icon);

    FMH::MODEL_LIST getHistory() const;
    FMH::MODEL_LIST getBookmarks() const;

    bool isBookmark(const QUrl &url);

    // Closed-tabs stack — persisted in RECENTLY_CLOSED so Ctrl+Shift+T survives
    // crashes and restarts. urls is a list of 1 or 2 URLs (split-view tabs).
    Q_INVOKABLE void pushClosedTab(const QStringList &urls);
    Q_INVOKABLE void pushClosedTabWithHistory(const QStringList &urls, const QVariantList &histories);
    Q_INVOKABLE bool restoreClosedPane(int pane, QObject *history);
    Q_INVOKABLE QStringList popClosedTab();
    Q_INVOKABLE bool hasClosedTabs() const;
    Q_INVOKABLE void clearClosedTabs();

private:
    static DBActions *m_instance;
    // Navigation state can contain form data. Keep it in memory only.
    QMap<qint64, QList<QByteArray>> m_closedHistories;
    QList<QByteArray> m_reopening;

    explicit DBActions(QObject *parent = nullptr);
    DBActions(const DBActions &) = delete;
    DBActions &operator=(const DBActions &) = delete;
    DBActions(DBActions &&) = delete;
    DBActions &operator=(DBActions &&) = delete;

    const QVariantList get(const QString &query, std::function<bool(QVariantMap &item)> modifier = nullptr) const;

Q_SIGNALS:
    void historyUrlInserted(UrlData data);
    void bookmarkInserted(UrlData data);
    void bookmarkRemoved(QUrl url);
    void iconInserted(QUrl url, QString icon);
    void historyCleared();
    void closedTabsChanged();

};
