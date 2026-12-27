// What each action asks, and exactly which commands it runs.
#include "applicationtest.h"

#include <QJsonArray>

class TransactionsTest : public ApplicationTest
{
    Q_OBJECT

    // The AUR is only offered on Arch Linux, whichever tools exist.
    int aur() const { return m_store->sourceIndex(u"aur"_s) >= 0 ? 1 : 0; }

    // Snap needs its daemon's socket: "touch /run/snapd.socket" in a container.
    int snap() const { return m_store->sourceIndex(u"snap"_s) >= 0 ? 1 : 0; }

    // Runs what's been prepared to its end.
    void finish()
    {
        QTRY_VERIFY_WITH_TIMEOUT(m_transactions->phase() == Transactions::Confirming || m_transactions->phase() == Transactions::News, 10000);
        // Where the tests run on another distribution, there's no Arch news to read.
        if (m_transactions->phase() == Transactions::News && m_store->news().isEmpty()) {
            m_transactions->ignoreNews();
            QTRY_VERIFY_WITH_TIMEOUT(m_transactions->phase() == Transactions::Confirming, 10000);
        }
        QVERIFY(!m_transactions->commands().isEmpty());
        m_transactions->confirm();
        QTRY_VERIFY_WITH_TIMEOUT(m_transactions->phase() == Transactions::Finished, 20000);
        QTRY_VERIFY_WITH_TIMEOUT(idle(), 20000);
    }

private Q_SLOTS:
    void init()
    {
        QFile::remove(Environment::state("state.json"));
        QFile::remove(Environment::state("calls.log"));
        QFile::remove(Environment::state("fail"));
        m_store->markNewsRead({u"example"_s});
        m_store->reload();
        QTRY_VERIFY_WITH_TIMEOUT(idle(), 20000);
        QCOMPARE(Environment::calls(u"pkexec"_s), QStringList());
    }
    void cleanup()
    {
        m_transactions->cancel();
        m_transactions->close();
        QCOMPARE(m_transactions->phase(), Transactions::Idle);
    }

    void listsUpdates()
    {
        QCOMPARE(m_store->updates()->count(), 9 + aur() + snap()); // 7 pacman, 2 Flatpak
        const auto kernel = find(m_store->updates(), u"linux"_s);
        QCOMPARE(kernel.value(u"installedVersion"_s), u"6.10.8.arch1-1"_s);
        QCOMPARE(kernel.value(u"availableVersion"_s), u"6.11.2.arch1-1"_s);
        QCOMPARE(kernel.value(u"downloadBytes"_s).toDouble(), 149.6 * 1024 * 1024);
    }

    void onePacmanUpdateUpgradesTheWholeSystem()
    {
        m_transactions->perform(u"update"_s, {find(m_store->updates(), u"mesa"_s)});
        finish();
        QVERIFY(m_transactions->fullUpgrade());
        // All of them, not only the one chosen.
        QCOMPARE(m_transactions->changes().size(), 7);
        QVERIFY(m_transactions->ok());
        QCOMPARE(Environment::calls(u"pkexec"_s), QStringList({u"pkexec --disable-internal-agent pacman -Syu --noconfirm"_s}));
        QCOMPARE(m_store->updates()->count(), 2 + aur() + snap());
    }

    void unreadNewsComesFirst()
    {
        if (m_store->news().isEmpty()) {
            QSKIP("Only on Arch Linux");
        }
        Settings::instance()->set(u"archNewsRead"_s, QStringList());
        m_transactions->perform(u"update"_s, {find(m_store->updates(), u"mesa"_s)});
        QTRY_VERIFY(m_transactions->phase() == Transactions::News);
        QCOMPARE(m_transactions->notices(), QStringList({u"Example notice"_s}));
        QCOMPARE(Environment::calls(u"pkexec"_s), QStringList());
        m_transactions->ignoreNews();
        QTRY_VERIFY(m_transactions->phase() == Transactions::Confirming);
    }

    void flatpaksUpdateIndividually()
    {
        m_transactions->perform(u"update"_s, {find(m_store->updates(), u"org.kde.krita"_s)});
        finish();
        QVERIFY(m_transactions->ok());
        QCOMPARE(Environment::calls(u"flatpak update"_s), QStringList({u"flatpak update -y --noninteractive org.kde.krita"_s}));
        QCOMPARE(Environment::calls(u"pkexec"_s), QStringList());
        QCOMPARE(m_store->updates()->find(u"org.kde.krita"_s), -1);
        QVERIFY(m_store->updates()->find(u"com.obsproject.Studio"_s) >= 0);
    }

    void removalShowsThePlanAndRunsOnlyWhenConfirmed()
    {
        const QVariantList vlc{find(m_store->installed(), u"vlc"_s)};
        m_transactions->perform(u"remove"_s, vlc);
        QTRY_VERIFY(m_transactions->phase() == Transactions::Confirming);
        QVERIFY(m_transactions->destructive());
        QVERIFY(m_transactions->plan().contains("vlc"_L1));
        QCOMPARE(m_transactions->changes().size(), 1);
        const QVariantMap change = m_transactions->changes().constFirst().toMap();
        QCOMPARE(change.value(u"action"_s), u"remove"_s);
        QCOMPARE(change.value(u"name"_s), u"vlc"_s);
        QVERIFY(!change.value(u"version"_s).toString().isEmpty());
        QVERIFY(!change.value(u"extra"_s).toBool());
        m_transactions->cancel();
        QTest::qWait(300);
        QCOMPARE(Environment::calls(u"pkexec"_s), QStringList());
        m_transactions->perform(u"remove"_s, vlc);
        finish();
        QCOMPARE(Environment::calls(u"pkexec"_s), QStringList({u"pkexec --disable-internal-agent pacman -Rs --noconfirm vlc"_s}));
        QCOMPARE(m_store->installed()->find(u"vlc"_s), -1);
    }

    void neededPackagesAreNotRemoved()
    {
        m_transactions->perform(u"remove"_s, {find(m_store->installed(), u"qt6-base"_s)});
        QTRY_VERIFY(m_transactions->phase() == Transactions::Finished);
        QVERIFY(!m_transactions->ok());
        QVERIFY(m_transactions->commands().isEmpty());
        QCOMPARE(m_transactions->changes().size(), 1);
        QCOMPARE(m_transactions->changes().constFirst().toMap().value(u"name"_s), u"plasma-desktop"_s);
        QCOMPARE(Environment::calls(u"pkexec"_s), QStringList());
    }

    void installingWarnsAboutPendingUpdates()
    {
        m_store->search(u"gimp"_s, u"name"_s, m_store->sourceIndex(u"pacman"_s));
        QTRY_VERIFY(m_store->results()->find(u"gimp"_s) >= 0);
        m_transactions->perform(u"install"_s, {find(m_store->results(), u"gimp"_s)});
        QTRY_VERIFY(m_transactions->phase() == Transactions::Confirming);
        QCOMPARE(m_transactions->pendingUpdates(), 7);
        finish();
        QVERIFY(m_store->installed()->find(u"gimp"_s) >= 0);
    }

    void reinstallingIsRefusedWithAPendingUpdate()
    {
        m_transactions->perform(u"reinstall"_s, {find(m_store->installed(), u"mesa"_s)});
        QTRY_VERIFY(m_transactions->phase() == Transactions::Finished);
        QVERIFY(!m_transactions->ok());
        QVERIFY(m_transactions->message().contains("pending update"_L1));
        QCOMPARE(Environment::calls(u"pkexec"_s), QStringList());
    }

    void failuresAreReportedAndStopTheRest()
    {
        Environment::write(Environment::state("fail"), "pacman -Syu\n");
        m_transactions->updateAll();
        finish();
        QVERIFY(!m_transactions->ok());
        QVERIFY(m_transactions->log().contains("conflicting files"_L1));
        QVERIFY(m_transactions->message().contains("conflicting files"_L1));
        QCOMPARE(Environment::calls(u"flatpak update"_s), QStringList());
        QCOMPARE(m_store->updates()->count(), 9 + aur() + snap());
    }

    void snapsAreManaged()
    {
        if (!snap()) {
            QSKIP("Snap isn't available here");
        }
        m_transactions->perform(u"update"_s, {find(m_store->updates(), u"hello-world"_s)});
        finish();
        QVERIFY(m_transactions->ok());
        QCOMPARE(m_store->updates()->find(u"hello-world"_s), -1);
        m_transactions->close();
        m_transactions->named({{u"what"_s, u"snap"_s}, {u"value"_s, u"channel"_s}, {u"name"_s, u"hello-world"_s}, {u"argument"_s, u"latest/edge"_s}}, u"Switch"_s, {});
        finish();
        m_transactions->close();
        m_transactions->named({{u"what"_s, u"snap"_s}, {u"value"_s, u"disconnect"_s}, {u"name"_s, u"hello-world:network"_s}}, u"Disconnect"_s, {});
        finish();
        QCOMPARE(Environment::calls(u"pkexec"_s),
                 QStringList({u"pkexec --disable-internal-agent snap refresh hello-world"_s,
                              u"pkexec --disable-internal-agent snap refresh hello-world --channel=latest/edge"_s,
                              u"pkexec --disable-internal-agent snap disconnect hello-world:network"_s}));
    }

    // Everything here stays inside the throwaway home folder.
    void userFilesSurviveARoundTrip()
    {
        const auto call = [](const QString &method, const QJsonObject &args = {}) { return Bridge::callBlocking(method, args); };
        const QString home = qEnvironmentVariable("HOME");
        QDir().mkpath(home + u"/.config/example"_s);
        const QString file = home + u"/.config/example/settings.conf"_s;
        const auto text = [&] {
            QFile f(file);
            return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
        };
        for (const bool compressed : {true, false}) {
            Environment::write(file, "before");
            const QString target = compressed ? home + u"/backup.tar.gz"_s : home;
            const auto created = call(u"backup_create"_s, {{u"paths"_s, QJsonArray{u".config"_s}}, {u"destination"_s, target}, {u"compressed"_s, compressed}});
            QCOMPARE(created.error, QString());
            const QString path = created.value[u"path"_s].toString();
            Environment::write(file, "after");
            const auto preview = call(u"backup_preview"_s, {{u"path"_s, path}});
            QCOMPARE(preview.error, QString());
            QCOMPARE(preview.value[u"preview"_s][u"replaced"_s].toInt(), 1);
            // Looking changes nothing.
            QCOMPARE(text(), QByteArray("after"));
            QCOMPARE(call(u"backup_restore"_s, {{u"token"_s, preview.value[u"token"_s]}}).error, QString());
            QCOMPARE(text(), QByteArray("before"));
            // An existing backup is never replaced.
            if (compressed) {
                QVERIFY(!call(u"backup_create"_s, {{u"paths"_s, QJsonArray{u".config"_s}}, {u"destination"_s, target}, {u"compressed"_s, true}}).error.isEmpty());
            }
        }

        const QJsonObject list{{u"path"_s, home + u"/packages.json"_s}};
        QCOMPARE(call(u"export"_s, list).error, QString());
        QCOMPARE(call(u"import"_s, list).value.toArray().size(), 0);
        m_transactions->perform(u"remove"_s, {find(m_store->installed(), u"vlc"_s)});
        finish();
        const auto missing = call(u"import"_s, list).value.toArray();
        QCOMPARE(missing.size(), 1);
        QCOMPARE(missing[0][u"name"_s].toString(), u"vlc"_s);

        const QString trashed = qEnvironmentVariable("XDG_DATA_HOME") + u"/Trash/files/old.txt"_s;
        QDir().mkpath(QFileInfo(trashed).path());
        Environment::write(trashed, "rubbish");
        const auto trash = [&]() -> QJsonValue {
            for (const auto &area : call(u"user_areas"_s).value.toArray()) {
                if (area[u"title"_s].toString().startsWith("Trash"_L1)) {
                    return area[u"token"_s];
                }
            }
            return {};
        };
        const QJsonObject first{{u"token"_s, trash()}};
        const auto files = call(u"area_files"_s, first).value.toArray();
        QCOMPARE(files.size(), 1);
        QVERIFY(files[0].toString().endsWith(trashed));
        // Changed since it was listed: refused.
        Environment::write(trashed, "changed meanwhile");
        QVERIFY(!call(u"area_delete"_s, first).error.isEmpty());
        QVERIFY(QFile::exists(trashed));
        QCOMPARE(call(u"area_delete"_s, {{u"token"_s, trash()}}).value.toInt(), 1);
        QVERIFY(!QFile::exists(trashed));
    }

    void flatpakPermissionsStayTheUsersOwn()
    {
        const auto set = [](const QJsonObject &args) { return Bridge::callBlocking(u"permission_set"_s, args).error; };
        QCOMPARE(set({{u"app"_s, u"org.kde.krita"_s}, {u"kind"_s, u"shared"_s}, {u"key"_s, u"network"_s}, {u"enabled"_s, false}}), QString());
        QCOMPARE(Bridge::callBlocking(u"permission_reset"_s, {{u"app"_s, u"org.kde.krita"_s}}).error, QString());
        const QStringList calls = Environment::calls(u"flatpak override"_s);
        QCOMPARE(calls.size(), 2);
        QVERIFY(calls[0].contains("--user"_L1) && calls[0].contains("--unshare=network"_L1));
        QVERIFY(calls[1].contains("--user"_L1) && calls[1].contains("--reset"_L1));
        QCOMPARE(Environment::calls(u"pkexec"_s), QStringList());
    }

    void aurUpdatesNeedAReview()
    {
        if (!aur()) {
            QSKIP("Only on Arch Linux");
        }
        QSignalSpy review(m_transactions, &Transactions::aurReviewRequested);
        m_transactions->perform(u"update"_s, {find(m_store->updates(), u"example-git"_s)});
        QTRY_COMPARE(review.count(), 1);
        QCOMPARE(review.first().first().toStringList(), QStringList({u"example-git"_s}));
        QCOMPARE(m_transactions->phase(), Transactions::Idle);
        QCOMPARE(Environment::calls(u"pkexec"_s), QStringList());
    }
};

int main(int argc, char *argv[])
{
    return runTest<TransactionsTest>(argc, argv);
}
#include "tst_transactions.moc"
