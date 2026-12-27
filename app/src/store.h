// What the pages show: package sources, their packages, and the catalog.
#pragma once

#include "recordmodel.h"

#include <QFont>
#include <QJSEngine>
#include <QJsonObject>
#include <QQmlEngine>

class Store : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // False until the package sources are known.
    Q_PROPERTY(bool ready READ ready NOTIFY systemChanged)
    // version, system, family, news, support
    Q_PROPERTY(QVariantMap system READ system NOTIFY systemChanged)
    Q_PROPERTY(QVariantList sources READ sources NOTIFY systemChanged)
    Q_PROPERTY(RecordModel *catalog READ catalog CONSTANT)
    Q_PROPERTY(RecordModel *installed READ installed CONSTANT)
    Q_PROPERTY(RecordModel *updates READ updates CONSTANT)
    Q_PROPERTY(RecordModel *results READ results CONSTANT)
    Q_PROPERTY(bool catalogLoading READ catalogLoading NOTIFY loadingChanged)
    Q_PROPERTY(bool catalogStateLoading READ catalogStateLoading NOTIFY loadingChanged)
    Q_PROPERTY(bool installedLoading READ installedLoading NOTIFY loadingChanged)
    Q_PROPERTY(bool updatesLoading READ updatesLoading NOTIFY loadingChanged)
    Q_PROPERTY(bool searching READ searching NOTIFY loadingChanged)
    // Sources that couldn't be read, by what was being loaded.
    Q_PROPERTY(QVariantMap problems READ problems NOTIFY problemsChanged)
    Q_PROPERTY(QString query READ query NOTIFY queryChanged)
    Q_PROPERTY(QVariantList news READ news NOTIFY newsChanged)
    Q_PROPERTY(QString newsError READ newsError NOTIFY newsChanged)
    Q_PROPERTY(bool newsLoading READ newsLoading NOTIFY newsChanged)
    Q_PROPERTY(int unreadNews READ unreadNews NOTIFY newsChanged)
    // {version, url} of a newer Athena, or empty.
    Q_PROPERTY(QVariantMap newRelease READ newRelease NOTIFY newReleaseChanged)

public:
    static Store *instance();
    static Store *create(QQmlEngine *, QJSEngine *);

    // Names with a desktop entry count as applications, catalog or not.
    void setDesktopNames(const QSet<QString> &names);

    bool ready() const { return m_ready; }
    QVariantMap system() const { return m_system; }
    QVariantList sources() const { return m_sources; }
    RecordModel *catalog() { return &m_catalog; }
    RecordModel *installed() { return &m_installed.model; }
    RecordModel *updates() { return &m_updates.model; }
    RecordModel *results() { return &m_results.model; }
    bool catalogLoading() const { return m_catalogLoading; }
    bool catalogStateLoading() const { return m_statePending > 0; }
    bool installedLoading() const { return m_installed.pending > 0; }
    bool updatesLoading() const { return m_updates.pending > 0; }
    bool searching() const { return m_results.pending > 0; }
    QVariantMap problems() const { return m_problems; }
    QString query() const { return m_query; }
    QVariantList news() const { return m_news; }
    QString newsError() const { return m_newsError; }
    bool newsLoading() const { return m_newsLoading; }
    int unreadNews() const;
    QVariantMap newRelease() const { return m_newRelease; }

    // Detects the package sources, then loads everything.
    // Kirigami.Theme.fixedWidthFont needs a newer Kirigami than Debian 13 has.
    Q_INVOKABLE QFont fixedFont() const;
    Q_INVOKABLE void start();
    Q_INVOKABLE void reload();
    // Reads the catalog files again too.
    Q_INVOKABLE void reloadCatalog() { loadCatalog(true); }
    Q_INVOKABLE void loadUpdates();
    Q_INVOKABLE void loadNews();
    // `mode`: name, provides, or requires. `source` -1 asks every source.
    Q_INVOKABLE void search(const QString &query, const QString &mode, int source);
    // The index of a source by key (pacman, aur, flatpak...), or -1.
    Q_INVOKABLE int sourceIndex(const QString &key) const;
    Q_INVOKABLE QString sourceLabel(int source) const;
    // The pending update for a package, or an empty map.
    Q_INVOKABLE QVariantMap updateFor(int source, const QString &name) const;
    Q_INVOKABLE bool newsUnread(const QString &id) const;
    Q_INVOKABLE void markNewsRead(const QStringList &ids);
    Q_INVOKABLE QString formatBytes(double bytes) const;
    Q_INVOKABLE QString formatDate(double timestamp) const;
    Q_INVOKABLE QString formatDateTime(double timestamp) const;
    Q_INVOKABLE void copy(const QString &text);
    Q_INVOKABLE void openUrl(const QUrl &url);
    // Opens a folder under the user's Flatpak data in the file manager.
    Q_INVOKABLE void openFolder(const QString &path);
    Q_INVOKABLE QString localPath(const QUrl &url) const;

Q_SIGNALS:
    void systemChanged();
    void loadingChanged();
    void problemsChanged();
    void queryChanged();
    void newsChanged();
    void newReleaseChanged();
    // After a transaction or another change to what's installed.
    void packagesChanged();
    // A short message at the bottom of the window.
    void toast(const QString &text);
    // Open a page from outside the window: updates, news...
    void pageRequested(const QString &page);
    void problem(const QString &title, const QString &text);

private:
    Store();

    // A list put together from every source's answer.
    struct List {
        RecordModel model;
        QMap<int, QList<QVariantMap>> parts;
        int pending = 0;
        int generation = 0;
    };
    void load(List &list, const QString &method, const QJsonObject &args, int only, std::function<void()> done = {});
    void publish(List &list);
    void loadCatalog(bool reload);
    void loadCatalogState();
    void applyCatalogState();
    void applyUpdates();
    void applyDesktopNames();
    void setProblem(const QString &what, int source, const QString &error);

    bool m_ready = false;
    QVariantMap m_system;
    QVariantList m_sources;
    RecordModel m_catalog;
    List m_installed, m_updates, m_results;
    bool m_catalogLoading = false;
    int m_catalogGeneration = 0;
    int m_statePending = 0;
    int m_stateGeneration = 0;
    QHash<QString, QVariantMap> m_state;
    QSet<QString> m_desktopNames;
    QVariantMap m_problems;
    QString m_query;
    QVariantList m_news;
    QString m_newsError;
    bool m_newsLoading = false;
    QVariantMap m_newRelease;
};
