// Real packages, real repositories, real authorization. It installs, removes
// and updates software, so it only runs in the throwaway containers that
// system-test.sh starts, and never as part of ctest.
//
// Each function is a step; the script runs them in order, some in a process of
// their own because Athena looks for package managers once, when it starts.
#include "application.h"
#include "bridge.h"
#include "recordmodel.h"
#include "settings.h"
#include "store.h"
#include "transactions.h"

#include <QApplication>
#include <QDir>
#include <QJsonArray>
#include <QProcess>
#include <QQmlApplicationEngine>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QTest>

using namespace Qt::StringLiterals;

class SystemTest : public QObject
{
    Q_OBJECT

    QQmlApplicationEngine m_engine;
    Store *m_store = Store::instance();
    Transactions *m_transactions = Transactions::instance();
    QString m_native;
    bool m_arch = false;

    bool idle() const
    {
        return m_store->ready() && !m_store->catalogLoading() && !m_store->catalogStateLoading() && !m_store->installedLoading() && !m_store->updatesLoading() && !m_store->newsLoading();
    }
    int source(const QString &key) const { return m_store->sourceIndex(key); }
    QVariantMap record(const QString &name, const QString &key = {}) const
    {
        const QString from = key.isEmpty() ? m_native : key;
        return {{u"source"_s, source(from)}, {u"sourceKey"_s, from}, {u"name"_s, name}};
    }
    bool installed(const QString &name) const { return m_store->installed()->find(name) >= 0; }
    static QJsonValue call(const QString &method, const QJsonObject &args = {})
    {
        const auto answer = Bridge::callBlocking(method, args);
        if (!answer.error.isEmpty()) {
            qWarning("%s: %s", qPrintable(method), qPrintable(answer.error));
        }
        return answer.value;
    }
    static QString error(const QString &method, const QJsonObject &args) { return Bridge::callBlocking(method, args).error; }
    static QByteArray read(const QString &path)
    {
        QFile file(path);
        return file.open(QIODevice::ReadOnly) ? file.readAll() : QByteArray();
    }

    // Confirms what's been prepared and waits for the end. `works`: whether it should.
    void finish(bool works = true)
    {
        const auto phase = [this] { return m_transactions->phase(); };
        QTRY_VERIFY_WITH_TIMEOUT(phase() == Transactions::News || phase() == Transactions::Confirming || phase() == Transactions::Running || phase() == Transactions::Finished, 180000);
        if (phase() == Transactions::News) {
            m_transactions->ignoreNews();
            QTRY_VERIFY_WITH_TIMEOUT(phase() != Transactions::Preparing, 180000);
        }
        for (const QString &command : m_transactions->commands()) {
            qInfo("$ %s", qPrintable(command));
        }
        m_transactions->confirm();
        QTRY_VERIFY_WITH_TIMEOUT(phase() == Transactions::Finished, 1500000);
        qInfo("%s %s", m_transactions->ok() ? "ok" : "failed:", qPrintable(m_transactions->message()));
        if (m_transactions->ok() != works) {
            qWarning("%s\n%s", qPrintable(m_transactions->message()), qPrintable(m_transactions->log().right(6000)));
        }
        QCOMPARE(m_transactions->ok(), works);
        QTRY_VERIFY_WITH_TIMEOUT(idle(), 180000);
        m_transactions->close();
    }
#define FINISH(...)                                                                                                                                            \
    finish(__VA_ARGS__);                                                                                                                                       \
    if (QTest::currentTestFailed())                                                                                                                            \
    return
#define FINISH_REFRESH()                                                                                                                                       \
    m_transactions->named({{u"what"_s, u"refresh"_s}}, u"Refresh"_s, {});                                                                                      \
    FINISH()

private Q_SLOTS:
    void initTestCase()
    {
        QVERIFY(Application::load(m_engine));
        QTRY_VERIFY_WITH_TIMEOUT(idle(), 300000);
        m_arch = source(u"pacman"_s) >= 0;
        m_native = m_arch ? u"pacman"_s : u"dnf"_s;
        QVERIFY(source(m_native) >= 0);
        QVERIFY(m_store->installed()->count() > 50);
    }
    void cleanup()
    {
        m_transactions->cancel();
        m_transactions->close();
    }

    // No way to ask for a password: a clear failure, and nothing changes.
    void noAgent()
    {
        m_transactions->perform(u"install"_s, {record(u"tree"_s)});
        QVERIFY(m_transactions->log().isEmpty());
        FINISH(false);
        QVERIFY2(m_transactions->message().contains("no polkit authentication agent"_L1), qPrintable(m_transactions->message()));
        QVERIFY(!installed(u"tree"_s));
    }
    // Run with an agent that's given the wrong password, then the right one.
    void passwordRefused()
    {
        QTest::qWait(3000); // For the agent to start.
        m_transactions->perform(u"install"_s, {record(u"tree"_s)});
        FINISH(false);
        QVERIFY2(m_transactions->message().contains("nothing was changed"_L1), qPrintable(m_transactions->message()));
        QVERIFY(!installed(u"tree"_s));
    }
    void passwordAccepted()
    {
        QTest::qWait(3000);
        m_transactions->perform(u"install"_s, {record(u"tree"_s)});
        FINISH();
        QVERIFY(installed(u"tree"_s));
        m_transactions->perform(u"remove"_s, {record(u"tree"_s)});
        FINISH();
    }

    void installReinstallRemove()
    {
        m_store->search(u"tree"_s, u"name"_s, source(m_native));
        QTRY_VERIFY_WITH_TIMEOUT(!m_store->searching() && m_store->results()->find(u"tree"_s) >= 0, 60000);
        QVERIFY(QStandardPaths::findExecutable(u"tree"_s).isEmpty());
        m_transactions->perform(u"install"_s, {m_store->results()->get(m_store->results()->find(u"tree"_s))});
        QTRY_COMPARE_WITH_TIMEOUT(m_transactions->phase(), Transactions::Confirming, 120000);
        QVERIFY2(m_transactions->plan().contains("tree"_L1), qPrintable(m_transactions->plan()));
        FINISH();
        QVERIFY(installed(u"tree"_s));
        QVERIFY(!QStandardPaths::findExecutable(u"tree"_s).isEmpty());
        m_transactions->perform(u"reinstall"_s, {record(u"tree"_s)});
        FINISH();
        QVERIFY(installed(u"tree"_s));
        m_transactions->perform(u"remove"_s, {record(u"tree"_s)});
        FINISH();
        QVERIFY(!installed(u"tree"_s));
        QVERIFY(QStandardPaths::findExecutable(u"tree"_s).isEmpty());
    }
    void unknownPackageFails()
    {
        m_transactions->perform(u"install"_s, {record(u"athena-no-such-package"_s)});
        FINISH(false);
    }

    void downloads_data()
    {
        QTest::addColumn<bool>("dependencies");
        QTest::newRow("alone") << false;
        QTest::newRow("with dependencies") << true;
    }
    void downloads()
    {
        QFETCH(bool, dependencies);
        QTemporaryDir folder;
        m_transactions->download({record(u"w3m"_s)}, QUrl::fromLocalFile(folder.path()), dependencies);
        FINISH();
        const auto files = QDir(folder.path()).entryList(QDir::Files);
        qInfo() << files;
        QVERIFY(!files.filter(u"w3m-"_s).isEmpty());
        QVERIFY2(dependencies ? files.size() > 1 : files.size() == 1, qPrintable(files.join(u' ')));
        QVERIFY(!installed(u"w3m"_s));
    }

    void groups()
    {
        const auto all = call(u"groups"_s, {{u"source"_s, source(m_native)}}).toArray();
        QVERIFY(all.size() > 10);
        const QString id = qEnvironmentVariable("ATHENA_TEST_GROUP");
        const auto members = [&] {
            QVariantList missing, present;
            for (const auto &member : call(u"group"_s, {{u"source"_s, source(m_native)}, {u"id"_s, id}, {u"meta"_s, false}})[u"packages"_s].toArray()) {
                (member[u"installed"_s].toBool() ? present : missing).append(record(member[u"name"_s].toString()));
            }
            return std::pair(missing, present);
        };
        const auto before = members();
        QVERIFY(!before.first.isEmpty());
        m_transactions->perform(u"install"_s, before.first);
        FINISH();
        const auto between = members();
        QVERIFY2(between.first.isEmpty(), qPrintable(QDebug::toString(between.first)));
        m_transactions->perform(u"remove"_s, before.first);
        FINISH();
        QCOMPARE(members().first.size(), before.first.size());
    }

    void unusedDependencies()
    {
        const QString orphan = qEnvironmentVariable("ATHENA_TEST_ORPHAN");
        QVERIFY(installed(orphan));
        const auto plan = call(u"unused"_s, {{u"source"_s, source(m_native)}});
        QVERIFY2(plan[u"preview"_s].toString().contains(orphan), qPrintable(plan[u"preview"_s].toString()));
        m_transactions->runPlan(plan.toObject().toVariantMap(), u"Remove unused"_s, {}, true, true);
        FINISH();
        QVERIFY(!installed(orphan));
    }
    void packageCache()
    {
        const auto before = call(u"cleanup_packages"_s, {{u"source"_s, source(m_native)}});
        QVERIFY(before.isObject());
        m_transactions->runPlan(before.toObject().toVariantMap(), u"Clean cache"_s, {}, true, true);
        FINISH();
        const auto after = call(u"cleanup_packages"_s, {{u"source"_s, source(m_native)}});
        qInfo("%s → %s", qPrintable(before[u"size"_s].toString()), qPrintable(after[u"size"_s].toString()));
        QVERIFY(after[u"bytes"_s].toDouble() < before[u"bytes"_s].toDouble());
    }

    void refreshesPackageLists()
    {
        m_transactions->named({{u"what"_s, u"refresh"_s}}, u"Refresh"_s, {});
        FINISH();
    }
    void switchesRepositories()
    {
        const QString id = qEnvironmentVariable("ATHENA_TEST_REPOSITORY");
        const auto find = [&] {
            for (const auto &repository : call(u"repositories"_s, {{u"source"_s, source(m_native)}}).toArray()) {
                if (repository[u"name"_s].toString() == id || repository[u"id"_s].toString() == id) {
                    return repository.toObject();
                }
            }
            return QJsonObject();
        };
        const auto before = find();
        QVERIFY(!before.isEmpty());
        for (const bool enabled : {!before[u"enabled"_s].toBool(), before[u"enabled"_s].toBool()}) {
            QCOMPARE(error(u"repository_enable"_s, {{u"source"_s, source(m_native)}, {u"id"_s, before[u"id"_s]}, {u"enabled"_s, enabled}}), QString());
            QCOMPARE(find()[u"enabled"_s].toBool(), enabled);
            // The package manager still accepts its configuration.
            FINISH_REFRESH();
        }
    }
    // Last: the new repository is empty.
    void addsRepository()
    {
        const QJsonObject values = m_arch ? QJsonObject{{u"name"_s, u"athenatest"_s}, {u"server"_s, u"file:///srv/athenatest"_s}}
                                          : QJsonObject{{u"id"_s, u"athenatest"_s}, {u"baseurl"_s, u"file:///srv/athenatest"_s}, {u"name"_s, u"Athena Test"_s}};
        QCOMPARE(error(u"repository_add"_s, {{u"source"_s, source(m_native)}, {u"values"_s, values}}), QString());
        const auto all = call(u"repositories"_s, {{u"source"_s, source(m_native)}}).toArray();
        QVERIFY(std::any_of(all.begin(), all.end(), [](const auto &r) { return (r[u"name"_s] == u"athenatest"_s || r[u"id"_s] == u"athenatest"_s) && r[u"enabled"_s].toBool(); }));
        FINISH_REFRESH();
    }
    void addsCopr()
    {
        QCOMPARE(error(u"repository_add"_s, {{u"source"_s, source(m_native)}, {u"values"_s, QJsonObject{{u"copr"_s, qEnvironmentVariable("ATHENA_TEST_COPR")}}}}), QString());
        const auto all = call(u"repositories"_s, {{u"source"_s, source(m_native)}}).toArray();
        QVERIFY(std::any_of(all.begin(), all.end(), [](const auto &r) { return r[u"id"_s].toString().contains("copr"_L1) && r[u"enabled"_s].toBool(); }));
        QVERIFY(!error(u"repository_add"_s, {{u"source"_s, source(m_native)}, {u"values"_s, QJsonObject{{u"copr"_s, u"not a project"_s}}}}).isEmpty());
    }

    void capabilities()
    {
        for (const auto &[how, what] : {std::pair(u"provides"_s, m_arch ? u"sh"_s : u"/usr/bin/bash"_s), std::pair(u"requires"_s, u"zlib"_s)}) {
            m_store->search(what, how, source(m_native));
            QTRY_VERIFY_WITH_TIMEOUT(!m_store->searching(), 120000);
            qInfo("%s %s: %d", qPrintable(how), qPrintable(what), m_store->results()->count());
            QVERIFY(m_store->results()->count() > 0);
            QVERIFY(how != "provides"_L1 || m_store->results()->find(u"bash"_s) >= 0);
        }
    }

    // Arch: an older version from the archive, then the only way back.
    void otherVersionThenFullUpdate()
    {
        const auto versions = call(u"versions"_s, {{u"name"_s, u"htop"_s}, {u"archive"_s, true}}).toArray();
        QVERIFY(versions.size() > 1);
        m_transactions->perform(u"install"_s, {record(u"htop"_s)});
        FINISH();
        const QString current = m_store->installed()->get(m_store->installed()->find(u"htop"_s))[u"installedVersion"_s].toString();
        QJsonObject older;
        for (const auto &version : versions) {
            if (version[u"version"_s].toString() != current) {
                older = version.toObject();
                break;
            }
        }
        m_transactions->runPlan(older.toVariantMap(), u"Install?"_s, {});
        FINISH();
        QCOMPARE(m_store->installed()->get(m_store->installed()->find(u"htop"_s))[u"installedVersion"_s].toString(), older[u"version"_s].toString());
        // pacman keeps what it downloaded.
        QVERIFY(!call(u"versions"_s, {{u"name"_s, u"htop"_s}, {u"archive"_s, false}}).toArray().isEmpty());
        QVERIFY(m_store->updates()->find(u"htop"_s) >= 0);
        m_transactions->perform(u"reinstall"_s, {record(u"htop"_s)});
        QTRY_COMPARE_WITH_TIMEOUT(m_transactions->phase(), Transactions::Finished, 60000);
        QVERIFY(m_transactions->message().contains("pending update"_L1));
        m_transactions->close();
        m_transactions->perform(u"update"_s, {record(u"htop"_s)});
        FINISH();
        QCOMPARE(m_store->updates()->find(u"htop"_s), -1);
        QCOMPARE(m_store->installed()->get(m_store->installed()->find(u"htop"_s))[u"installedVersion"_s].toString(), current);
    }
    // Fedora: single updates are supported, then everything.
    void updatesOneThenAll()
    {
        const int before = m_store->updates()->count();
        QVERIFY(before > 1);
        const QString name = m_store->updates()->value(0, RecordModel::Name).toString();
        m_transactions->perform(u"update"_s, {m_store->updates()->get(0)});
        FINISH();
        QCOMPARE(m_store->updates()->find(name), -1);
        qInfo("%s: %d updates → %d", qPrintable(name), before, m_store->updates()->count());
        m_transactions->updateAll(source(m_native));
        FINISH();
        QCOMPARE(m_store->updates()->count(), 0);
    }

    void ranksMirrors()
    {
        const QByteArray before = read(u"/etc/pacman.d/mirrorlist"_s);
        const auto plan = call(u"rank_mirrors"_s);
        QVERIFY(plan[u"preview"_s].toString().contains("Server = https://"_L1));
        QCOMPARE(read(u"/etc/pacman.d/mirrorlist"_s), before);
        m_transactions->runPlan(plan.toObject().toVariantMap(), u"Save?"_s, {});
        FINISH();
        QCOMPARE(QString::fromUtf8(read(u"/etc/pacman.d/mirrorlist"_s)), plan[u"preview"_s].toString());
        const auto backups = QDir(u"/etc/pacman.d"_s).entryList({u"mirrorlist.athena-*.bak"_s});
        QCOMPARE(backups.size(), 1);
        QCOMPARE(read(u"/etc/pacman.d/"_s + backups.first()), before);
        FINISH_REFRESH();
    }
    void fastestMirror()
    {
        m_transactions->named({{u"what"_s, u"fastest_mirror"_s}}, u"Fastest mirror?"_s, {});
        FINISH();
        QProcess dnf;
        dnf.start(u"dnf"_s, {u"--dump-main-config"_s});
        QVERIFY(dnf.waitForFinished(60000));
        const QString config = QString::fromUtf8(dnf.readAll());
        QVERIFY2(config.contains(QRegularExpression(u"fastestmirror = (1|True)"_s, QRegularExpression::CaseInsensitiveOption)), qPrintable(config.left(3000)));
    }

    // "flatpak install", "snap remove", ... in ATHENA_TEST_SUPPORT.
    void support()
    {
        const QStringList words = qEnvironmentVariable("ATHENA_TEST_SUPPORT").split(u' ');
        m_transactions->named({{u"what"_s, u"support"_s}, {words[0], words[1]}}, u"Configure package sources"_s, {});
        FINISH();
        QCOMPARE(!QStandardPaths::findExecutable(words[0]).isEmpty(), words[1] == "install"_L1);
    }
    void catalogSupport()
    {
        const QString name = m_arch ? u"archlinux-appstream-data"_s : u"appstream-data"_s;
        m_transactions->perform(u"install"_s, {record(name)});
        FINISH();
        QTRY_VERIFY_WITH_TIMEOUT(idle(), 180000);
        QVERIFY(installed(name));
        // It shows up without a restart.
        QTRY_VERIFY_WITH_TIMEOUT(m_store->catalog()->count() > 100, 180000);
        qInfo("%d applications", m_store->catalog()->count());
        QTRY_VERIFY_WITH_TIMEOUT(idle(), 180000);
    }

    // A small application in two branches of a repository on disk.
    void flatpaks()
    {
        const int from = source(u"flatpak"_s);
        QVERIFY(from >= 0);
        const QString app = u"org.example.Athena"_s;
        const auto remotes = [&] { return call(u"repositories"_s, {{u"source"_s, from}}).toArray(); };
        QJsonObject remote;
        for (const auto &entry : remotes()) {
            remote = entry[u"id"_s].toString().contains("athenatest"_L1) ? entry.toObject() : remote;
        }
        QVERIFY(!remote.isEmpty());
        for (const bool enabled : {false, true}) {
            QCOMPARE(error(u"repository_enable"_s, {{u"source"_s, from}, {u"id"_s, remote[u"id"_s]}, {u"enabled"_s, enabled}}), QString());
            const auto now = remotes();
            QVERIFY(std::any_of(now.begin(), now.end(), [&](const auto &r) { return r[u"id"_s] == remote[u"id"_s] && r[u"enabled"_s].toBool() == enabled; }));
        }

        // Every branch is offered, and the chosen one gets installed.
        FINISH_REFRESH();
        QTRY_VERIFY_WITH_TIMEOUT(m_store->catalog()->find(app) >= 0, 60000);
        QTRY_VERIFY_WITH_TIMEOUT(idle(), 60000);
        const auto offers = call(u"alternatives"_s, {{u"source"_s, from}, {u"name"_s, app}})[u"offers"_s].toArray();
        qInfo() << offers;
        QJsonObject beta;
        for (const auto &offer : offers) {
            beta = offer[u"branch"_s].toString() == "beta"_L1 ? offer.toObject() : beta;
        }
        QVERIFY(!beta.isEmpty());
        m_transactions->perform(u"install"_s, {beta.toVariantMap()});
        FINISH();
        QVERIFY(installed(app));
        QProcess flatpak;
        flatpak.start(u"flatpak"_s, {u"list"_s, u"--columns=application,branch"_s});
        QVERIFY(flatpak.waitForFinished());
        const QString list = QString::fromUtf8(flatpak.readAll());
        QVERIFY2(list.contains(app + u"\tbeta"_s) && !list.contains(app + u"\tstable"_s), qPrintable(list));

        // Permissions end up in the user's own overrides, and nowhere else.
        const auto resources = [&] { return QDebug::toString(call(u"permissions"_s, {{u"app"_s, app}})[u"resources"_s].toArray()); };
        const QString overrides = QDir::homePath() + u"/.local/share/flatpak/overrides/"_s + app;
        for (const auto &[kind, value] : {std::pair(u"filesystem"_s, u"~/Documents:ro"_s), std::pair(u"session talk"_s, u"org.example.Talk"_s), std::pair(u"session own"_s, u"org.example.Own"_s),
                                          std::pair(u"system talk"_s, u"org.example.SystemTalk"_s), std::pair(u"system own"_s, u"org.example.SystemOwn"_s), std::pair(u"environment"_s, u"ATHENA=1"_s)}) {
            const QJsonObject args{{u"app"_s, app}, {u"kind"_s, kind}, {u"value"_s, value}};
            QVERIFY2(!resources().contains(value), qPrintable(kind));
            QCOMPARE(error(u"permission_grant"_s, args), QString());
            QVERIFY2(resources().contains(value), qPrintable(kind + resources()));
            QVERIFY(QFile::exists(overrides));
            QCOMPARE(error(u"permission_revoke"_s, args), QString());
            QVERIFY2(!resources().contains(value), qPrintable(kind + resources()));
        }
        QCOMPARE(error(u"permission_reset"_s, {{u"app"_s, app}}), QString());
        QVERIFY(!QFile::exists(overrides));

        const QString data = QDir::homePath() + u"/.var/app/"_s + app;
        const auto makeData = [&] {
            QDir().mkpath(data + u"/config"_s);
            QFile file(data + u"/config/settings"_s);
            return file.open(QIODevice::WriteOnly) && file.write("x") == 1;
        };
        QVERIFY(makeData());
        QCOMPARE(error(u"flatpak_clear"_s, {{u"app"_s, app}}), QString());
        QVERIFY(!QFile::exists(data));
        QVERIFY(installed(app));
        m_transactions->perform(u"remove"_s, {m_store->installed()->get(m_store->installed()->find(app))});
        FINISH();
        QVERIFY(!installed(app));
        // What's left behind once it's gone.
        QVERIFY(makeData());
        const auto left = call(u"flatpak_data"_s).toArray();
        QVERIFY(std::any_of(left.begin(), left.end(), [&](const auto &d) { return d[u"name"_s] == app && !d[u"installed"_s].toBool() && d[u"hasData"_s].toBool(); }));
        QCOMPARE(error(u"flatpak_clear"_s, {{u"app"_s, app}, {u"leftovers"_s, true}}), QString());
        QVERIFY(!QFile::exists(data));
    }

    // git isn't there yet: what the review offers to install.
    void buildTools()
    {
        QCOMPARE(call(u"aur_ready"_s).toBool(), false);
        m_transactions->perform(u"install"_s, {record(u"base-devel"_s), record(u"git"_s)});
        FINISH();
        QCOMPARE(call(u"aur_ready"_s).toBool(), true);
    }
    void aurHelper()
    {
        const QString name = qEnvironmentVariable("ATHENA_TEST_AUR");
        const auto review = call(u"aur_prepare"_s, {{u"names"_s, QJsonArray{name}}});
        QJsonArray files;
        for (const auto &file : review[u"files"_s].toArray()) {
            qInfo("%s: %s", qPrintable(file[u"base"_s].toString()), qPrintable(file[u"name"_s].toString()));
            files.append(QJsonObject{{u"text"_s, file[u"text"_s]}, {u"reviewed"_s, true}});
        }
        QVERIFY(!files.isEmpty());
        m_transactions->buildReviewed(call(u"aur_approve"_s, {{u"token"_s, review[u"token"_s]}, {u"files"_s, files}}).toObject().toVariantMap());
        FINISH();
        QVERIFY(installed(name));
        // Listed under the AUR, and only there.
        int rows = 0;
        for (int row = 0; row < m_store->installed()->count(); ++row) {
            rows += m_store->installed()->value(row, RecordModel::Name).toString() == name;
        }
        QCOMPARE(rows, 1);
        QCOMPARE(m_store->installed()->get(m_store->installed()->find(name))[u"sourceKey"_s].toString(), u"aur"_s);
        m_transactions->perform(u"remove"_s, {record(name)});
        FINISH();
        QVERIFY(!installed(name));
    }

};

int main(int argc, char *argv[])
{
    if (argc >= 3 && qstrcmp(argv[1], "--execute-reviewed-aur") == 0) {
        return Bridge::executeReviewedAur(QString::fromLocal8Bit(argv[2]));
    }
    if (qEnvironmentVariable("ATHENA_SYSTEM_TEST") != "disposable"_L1 || !QFile::exists(u"/run/.containerenv"_s)) {
        qCritical("This test changes the system it runs on. Use app/tests/system-test.sh, which runs it in a container.");
        return 1;
    }
    QTemporaryDir config;
    qputenv("XDG_CONFIG_HOME", config.path().toUtf8());
    QFile settings(config.filePath(u"athenarc"_s));
    if (!settings.open(QIODevice::WriteOnly) || settings.write("[General]\nimported-gsettings=true\nsetup-complete=true\ncheck-releases=false\n") < 0) {
        return 1;
    }
    settings.close();
    Application::prepare();
    QApplication app(argc, argv);
    Application::setUp();
    SystemTest test;
    return QTest::qExec(&test, argc, argv);
}
#include "tst_system.moc"
