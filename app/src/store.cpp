#include "store.h"

#include "bridge.h"
#include "settings.h"

#include <KFormat>
#include <KIO/OpenUrlJob>
#include <KLocalizedString>
#include <QFontDatabase>
#include <QClipboard>
#include <QDateTime>
#include <QFileInfo>
#include <QGuiApplication>
#include <QLocale>
#include <QUrl>

using namespace Qt::StringLiterals;

Store *Store::instance()
{
    static Store *store = new Store;
    return store;
}

Store *Store::create(QQmlEngine *, QJSEngine *)
{
    QJSEngine::setObjectOwnership(instance(), QJSEngine::CppOwnership);
    return instance();
}

Store::Store()
{
    for (QObject *model : std::initializer_list<QObject *>{&m_catalog, &m_installed.model, &m_updates.model, &m_results.model}) {
        QJSEngine::setObjectOwnership(model, QJSEngine::CppOwnership);
    }
    m_updates.model.setLinkedSources({u"pacman"_s});
    connect(this, &Store::packagesChanged, this, [this] {
        reload();
        // Catalog data is itself packaged, and package lists bring new data.
        Bridge::call(u"catalog_changed"_s, {}, this, [this](const QJsonValue &changed, const QString &) {
            if (changed.toBool()) {
                loadCatalog(true);
            }
        });
    });
    connect(Settings::instance(), &Settings::changed, this, [this](const QString &name) {
        if (name == "archNewsRead"_L1) {
            Q_EMIT newsChanged();
        }
    });
}

void Store::start()
{
    const auto *settings = Settings::instance();
    const QJsonObject args{
        {u"dnfHours"_s, settings->value(u"dnfMetadataHours"_s).toInt()},
        {u"aur"_s, settings->flag(u"aurEnabled"_s)},
        {u"flatpak"_s, settings->flag(u"flatpakEnabled"_s)},
        {u"snap"_s, settings->flag(u"snapEnabled"_s)},
    };
    Bridge::call(u"init"_s, args, this, [this](const QJsonValue &value, const QString &error) {
        if (!error.isEmpty()) {
            Q_EMIT problem(i18n("Athena Couldn't Start"), error);
            return;
        }
        m_system = value.toObject().toVariantMap();
        m_sources = m_system.take(u"sources"_s).toList();
        m_ready = true;
        Q_EMIT systemChanged();
        // Names and icons in the other lists come from the catalog.
        loadCatalog(false);
        if (!m_system.value(u"news"_s).toMap().isEmpty()) {
            loadNews();
        }
    });
    if (settings->flag(u"checkReleases"_s)) {
        Bridge::call(u"release_check"_s, {}, this, [this](const QJsonValue &value, const QString &) {
            m_newRelease = value.toObject().toVariantMap();
            Q_EMIT newReleaseChanged();
        });
    }
}

void Store::reload()
{
    load(m_installed, u"installed"_s, {}, -1, [this] {
        applyUpdates();
    });
    loadUpdates();
    loadCatalogState();
}

void Store::loadUpdates()
{
    load(m_updates, u"updates"_s, {}, -1, [this] {
        applyUpdates();
    });
}

void Store::load(List &list, const QString &method, const QJsonObject &args, int only, std::function<void()> done)
{
    const int generation = ++list.generation;
    // The first time, sources show up as they answer. Later, the old list
    // stays until the new one is complete, so nothing jumps around.
    const bool fresh = list.model.count() == 0 || &list == &m_results;
    list.parts.clear();
    list.pending = 0;
    for (int source = 0; source < m_sources.size(); ++source) {
        if (only >= 0 && source != only) {
            continue;
        }
        ++list.pending;
        QJsonObject request = args;
        request.insert("source"_L1, source);
        Bridge::call(method, request, this, [this, &list, generation, source, method, fresh, done](const QJsonValue &value, const QString &error) {
            if (generation != list.generation) {
                return;
            }
            setProblem(method, source, error);
            QList<QVariantMap> &part = list.parts[source];
            for (const QJsonValue &record : value.toArray()) {
                part.append(record.toObject().toVariantMap());
            }
            --list.pending;
            if (list.pending == 0 || (fresh && !part.isEmpty())) {
                publish(list);
            }
            if (list.pending == 0 && done) {
                done();
            }
            Q_EMIT loadingChanged();
        });
    }
    Q_EMIT loadingChanged();
}

void Store::publish(List &list)
{
    // pacman lists the packages built from the AUR too. They belong to the AUR.
    QSet<QString> aur;
    const int aurSource = sourceIndex(u"aur"_s);
    const int pacman = sourceIndex(u"pacman"_s);
    if (&list != &m_results) {
        for (const QVariantMap &record : list.parts.value(aurSource)) {
            aur.insert(record.value(u"name"_s).toString());
        }
    }
    QList<QVariantMap> records;
    for (auto part = list.parts.cbegin(); part != list.parts.cend(); ++part) {
        for (const QVariantMap &record : part.value()) {
            if (part.key() != pacman || !aur.contains(record.value(u"name"_s).toString())) {
                records.append(record);
            }
        }
    }
    list.model.setRecords(records);
    if (&list == &m_installed) {
        applyDesktopNames();
    }
}

void Store::setDesktopNames(const QSet<QString> &names)
{
    m_desktopNames = names;
    applyDesktopNames();
}

void Store::applyDesktopNames()
{
    using R = RecordModel;
    for (int row = 0; row < m_installed.model.count(); ++row) {
        if (m_desktopNames.contains(m_installed.model.value(row, R::Name).toString())) {
            m_installed.model.setValue(row, R::IsApp, true);
        }
    }
    m_installed.model.valuesChanged({R::IsApp, R::Record});
}

void Store::applyUpdates()
{
    if (updatesLoading() || installedLoading()) {
        return;
    }
    using R = RecordModel;
    QHash<QString, QString> versions;
    const auto id = [](const RecordModel &model, int row) {
        return model.value(row, R::Source).toString() + u'|' + model.value(row, R::Name).toString();
    };
    for (int row = 0; row < m_updates.model.count(); ++row) {
        versions.insert(id(m_updates.model, row), m_updates.model.value(row, R::AvailableVersion).toString());
    }
    for (int row = 0; row < m_installed.model.count(); ++row) {
        m_installed.model.setValue(row, R::AvailableVersion, versions.value(id(m_installed.model, row)));
    }
    m_installed.model.valuesChanged({R::AvailableVersion, R::Record});
}

void Store::loadCatalog(bool reload)
{
    m_catalogLoading = true;
    Q_EMIT loadingChanged();
    const int generation = ++m_catalogGeneration;
    Bridge::call(u"catalog"_s, {{u"reload"_s, reload}}, this, [this, generation](const QJsonValue &value, const QString &error) {
        if (generation != m_catalogGeneration) {
            return;
        }
        QList<QVariantMap> apps;
        for (const QJsonValue &app : value[u"apps"_s].toArray()) {
            apps.append(app.toObject().toVariantMap());
        }
        m_catalog.setRecords(apps);
        m_catalogLoading = false;
        QStringList warnings;
        for (const QJsonValue &warning : value[u"warnings"_s].toArray()) {
            warnings.append(warning.toString());
        }
        setProblem(u"catalog"_s, -1, error.isEmpty() ? warnings.join(u'\n') : error);
        Q_EMIT loadingChanged();
        applyCatalogState();
        this->reload();
    });
}

void Store::loadCatalogState()
{
    const int generation = ++m_stateGeneration;
    m_statePending = 0;
    auto state = std::make_shared<QHash<QString, QVariantMap>>();
    for (int source = 0; source < m_sources.size(); ++source) {
        ++m_statePending;
        Bridge::call(u"catalog_state"_s, {{u"source"_s, source}}, this, [this, generation, state](const QJsonValue &value, const QString &) {
            if (generation != m_stateGeneration) {
                return;
            }
            const QJsonObject packages = value.toObject();
            for (auto it = packages.begin(); it != packages.end(); ++it) {
                state->insert(it.key(), it.value().toObject().toVariantMap());
            }
            if (--m_statePending == 0) {
                m_state = *state;
                applyCatalogState();
            }
            Q_EMIT loadingChanged();
        });
    }
    Q_EMIT loadingChanged();
}

void Store::applyCatalogState()
{
    using R = RecordModel;
    for (int row = 0; !m_state.isEmpty() && row < m_catalog.count(); ++row) {
        QVariantList offers = m_catalog.value(row, R::Offers).toList();
        QVariantMap best;
        for (QVariant &value : offers) {
            QVariantMap offer = value.toMap();
            const QVariantMap state = m_state.value(offer.value(u"sourceKey"_s).toString() + u'|' + offer.value(u"name"_s).toString());
            const bool installed = state.value(u"installed"_s).toBool();
            offer.insert(u"installed"_s, installed);
            value = offer;
            // The installed offer's facts, else the first offer that has any.
            if ((installed && !best.value(u"installed"_s).toBool()) || (best.isEmpty() && !state.isEmpty())) {
                best = state;
            }
        }
        const bool installed = best.value(u"installed"_s).toBool();
        m_catalog.setValue(row, R::Offers, offers);
        m_catalog.setValue(row, R::Installed, installed);
        m_catalog.setValue(row, installed ? R::InstalledVersion : R::AvailableVersion, best.value(u"version"_s));
        m_catalog.setValue(row, R::Size, best.value(u"size"_s));
        m_catalog.setValue(row, R::SizeBytes, best.value(u"sizeBytes"_s));
    }
    m_catalog.valuesChanged({R::Offers, R::Installed, R::InstalledVersion, R::AvailableVersion, R::Size, R::SizeBytes, R::Record});
}

void Store::setProblem(const QString &what, int source, const QString &error)
{
    const QString key = source < 0 ? what : what + u'|' + QString::number(source);
    if (error.isEmpty() ? m_problems.remove(key) > 0 : m_problems.value(key).toString() != error) {
        if (!error.isEmpty()) {
            m_problems.insert(key, error);
        }
        Q_EMIT problemsChanged();
    }
}

void Store::search(const QString &query, const QString &mode, int source)
{
    m_query = query.trimmed();
    Q_EMIT queryChanged();
    if (m_query.isEmpty()) {
        ++m_results.generation;
        m_results.pending = 0;
        m_results.model.setRecords({});
        Q_EMIT loadingChanged();
        return;
    }
    m_results.model.setRecords({});
    load(m_results, u"search"_s, {{u"query"_s, m_query}, {u"mode"_s, mode}}, source);
}

int Store::sourceIndex(const QString &key) const
{
    for (int i = 0; i < m_sources.size(); ++i) {
        if (m_sources.at(i).toMap().value(u"key"_s) == key) {
            return i;
        }
    }
    return -1;
}

QString Store::sourceLabel(int source) const
{
    return m_sources.value(source).toMap().value(u"label"_s).toString();
}

QVariantMap Store::updateFor(int source, const QString &name) const
{
    const RecordModel &model = m_updates.model;
    for (int row = 0; row < model.count(); ++row) {
        if (model.value(row, RecordModel::Source).toInt() == source && model.value(row, RecordModel::Name).toString() == name) {
            return model.get(row);
        }
    }
    return {};
}

void Store::loadNews()
{
    m_newsLoading = true;
    Q_EMIT newsChanged();
    Bridge::call(u"news"_s, {}, this, [this](const QJsonValue &value, const QString &error) {
        m_newsLoading = false;
        m_newsError = error;
        if (error.isEmpty()) {
            m_news = value.toArray().toVariantList();
        }
        Q_EMIT newsChanged();
    });
}

bool Store::newsUnread(const QString &id) const
{
    return !Settings::instance()->value(u"archNewsRead"_s).toStringList().contains(id);
}

int Store::unreadNews() const
{
    return std::count_if(m_news.cbegin(), m_news.cend(), [this](const QVariant &item) {
        return newsUnread(item.toMap().value(u"id"_s).toString());
    });
}

void Store::markNewsRead(const QStringList &ids)
{
    QStringList read = Settings::instance()->value(u"archNewsRead"_s).toStringList();
    for (const QString &id : ids) {
        if (!read.contains(id)) {
            read.append(id);
        }
    }
    Settings::instance()->set(u"archNewsRead"_s, read);
}

QFont Store::fixedFont() const
{
    return QFontDatabase::systemFont(QFontDatabase::FixedFont);
}

QString Store::formatBytes(double bytes) const
{
    return KFormat().formatByteSize(bytes);
}

QString Store::formatDate(double timestamp) const
{
    return timestamp > 0 ? QLocale().toString(QDateTime::fromSecsSinceEpoch(qint64(timestamp)).date(), QLocale::ShortFormat) : QString();
}

QString Store::formatDateTime(double timestamp) const
{
    return timestamp > 0 ? QLocale().toString(QDateTime::fromSecsSinceEpoch(qint64(timestamp)), QLocale::ShortFormat) : QString();
}

void Store::copy(const QString &text)
{
    QGuiApplication::clipboard()->setText(text);
}

void Store::openUrl(const QUrl &url)
{
    // Homepages come from package metadata: only ever open web pages.
    if (url.scheme() == "https"_L1 || url.scheme() == "http"_L1) {
        (new KIO::OpenUrlJob(url))->start();
    }
}

void Store::openFolder(const QString &path)
{
    if (QFileInfo(path).isDir()) {
        (new KIO::OpenUrlJob(QUrl::fromLocalFile(path), u"inode/directory"_s))->start();
    }
}

QString Store::localPath(const QUrl &url) const
{
    return url.toLocalFile();
}
