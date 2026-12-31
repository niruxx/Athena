// Features used the way a person would, against the fakes: found by their
// text, clicked, and checked by the commands that follow.
#include "applicationtest.h"

#include <QJsonArray>
#include <QClipboard>
#include <QProcess>
#include <QScopeGuard>

class FeaturesTest : public ApplicationTest
{
    Q_OBJECT

    static QString tools(const QString &name) { return qEnvironmentVariable("PATH").section(u':', 1, 1) + u'/' + name; }
    static QStringList privileged()
    {
        QStringList calls = Environment::calls(u"pkexec"_s);
        for (QString &call : calls) {
            call.remove(u"pkexec --disable-internal-agent "_s);
        }
        return calls;
    }
    bool arch() const { return m_store->system().value(u"family"_s) == u"arch"_s; }

    void click(const QString &text, Qt::MouseButton button = Qt::LeftButton)
    {
        QQuickItem *item = nullptr;
        QTRY_VERIFY2_WITH_TIMEOUT((item = findText(text)) && item->isEnabled(), qPrintable(text), 10000);
        // Popups slide in.
        QTest::qWait(300);
        item = findText(text);
        QVERIFY2(item, qPrintable(text));
        press(item, button);
        QTest::qWait(200);
    }
    bool shows(const QString &text) const { return findText(text) != nullptr; }
    void push(const QString &page, const QVariantMap &properties = {}) { QVERIFY(QMetaObject::invokeMethod(m_window, "push", Q_ARG(QString, page), Q_ARG(QVariant, properties))); }
    void open(const QString &page)
    {
        Q_EMIT m_store->pageRequested(page);
        QTest::qWait(500);
    }
    void openDialog(const QString &type, const QVariantMap &properties = {})
    {
        QVariant dialog;
        QVERIFY(QMetaObject::invokeMethod(m_window, "dialog", Q_RETURN_ARG(QVariant, dialog), Q_ARG(QString, type), Q_ARG(QVariant, properties)));
        QTRY_VERIFY(dialog.value<QObject *>()->property("opened").toBool());
    }
    // Everything visible, topmost last.
    static void collect(QQuickItem *item, QList<QQuickItem *> &found)
    {
        if (item->isVisible()) {
            found.append(item);
            for (auto *child : item->childItems()) {
                collect(child, found);
            }
        }
    }
    QList<QQuickItem *> visible(const char *type) const
    {
        QList<QQuickItem *> found;
        collect(m_window->contentItem()->parentItem() ? m_window->contentItem()->parentItem() : m_window->contentItem(), found);
        found.removeIf([type](const QQuickItem *item) { return !item->inherits(type); });
        return found;
    }
    // The visible control of a type whose accessible name is `name`.
    QQuickItem *control(const char *type, const QString &name) const
    {
        for (auto *item : visible(type)) {
            if (const auto *accessible = QAccessible::queryAccessibleInterface(item); accessible && accessible->text(QAccessible::Name) == name) {
                return item;
            }
        }
        return nullptr;
    }
    // Where several rows have the same button.
    void clickFirst(const QString &text)
    {
        const auto first = [&] {
            QQuickItem *found = nullptr;
            for (auto *item : visible("QQuickAbstractButton")) {
                if (item->property("text").toString() == text && item->isEnabled() && (!found || item->mapToScene({}).y() < found->mapToScene({}).y())) {
                    found = item;
                }
            }
            return found;
        };
        QTRY_VERIFY2_WITH_TIMEOUT(first(), qPrintable(text), 10000);
        QTest::qWait(300);
        press(first());
        QTest::qWait(200);
    }
    void enter(const QString &name, const QString &text)
    {
        QQuickItem *field = nullptr;
        QTRY_VERIFY2(field = control("QQuickTextField", name), qPrintable(name));
        press(field);
        QTRY_VERIFY(field->hasActiveFocus());
        for (const QChar character : text) {
            QTest::keyClick(m_window, character.toLatin1());
        }
        QCOMPARE(field->property("text").toString(), text);
    }
    // The transaction window's own button, then to the end.
    void confirm()
    {
        QTRY_COMPARE_WITH_TIMEOUT(m_transactions->phase(), Transactions::Confirming, 10000);
        click(m_transactions->verb());
        settle();
    }
    void settle()
    {
        QTRY_COMPARE_WITH_TIMEOUT(m_transactions->phase(), Transactions::Finished, 20000);
        QVERIFY2(m_transactions->ok(), qPrintable(m_transactions->log() + m_transactions->message()));
        QTRY_VERIFY_WITH_TIMEOUT(idle(), 20000);
        m_transactions->close();
        QTest::qWait(300);
    }
#define DO(step)                                                                                                                                               \
    step;                                                                                                                                                      \
    if (QTest::currentTestFailed())                                                                                                                            \
    return
#define ONLY_ON_ARCH                                                                                                                                           \
    if (!arch())                                                                                                                                               \
    QSKIP("Only on Arch Linux")

private Q_SLOTS:
    void init()
    {
        if (qEnvironmentVariableIsSet("ATHENA_TEST_NOTHING")) {
            return;
        }
        for (const char *name : {"state.json", "calls.log", "fail", "written"}) {
            QFile::remove(Environment::state(name));
        }
        QFile::remove(tools(u"snapper"_s));
        for (const QString &name : {u"skipConfirmations"_s, u"closeOnSuccess"_s, u"snapshotBeforeTransactions"_s}) {
            Settings::instance()->set(name, false);
        }
        Settings::instance()->set(u"logFolder"_s, QString());
        m_store->markNewsRead({u"example"_s});
        m_store->reload();
        QTRY_VERIFY_WITH_TIMEOUT(idle(), 20000);
        QTest::failOnWarning(QRegularExpression(u"niruxx/athena/(?!.*Image unavailable)"_s));
    }
    void cleanup()
    {
        // What it looked like, for whoever has to find out why.
        if (const QString folder = qEnvironmentVariable("ATHENA_TEST_PICTURES"); QTest::currentTestFailed() && !folder.isEmpty()) {
            m_window->grabWindow().save(folder + u'/' + QString::fromLatin1(QTest::currentTestFunction()) + u".png"_s);
        }
        m_transactions->cancel();
        m_transactions->close();
        for (int i = 0; i < 4; ++i) {
            QTest::keyClick(m_window, Qt::Key_Escape);
            QTest::qWait(150);
        }
    }

    void nothingFound()
    {
        if (!qEnvironmentVariableIsSet("ATHENA_TEST_NOTHING")) {
            QSKIP("Run on its own");
        }
        QCOMPARE(m_store->sources().size(), 0);
        QTRY_VERIFY(shows(u"No Package Manager Found"_s));
    }

    void newRelease()
    {
        QTRY_VERIFY(shows(u"Athena v9999.0.0 is available."_s) || shows(u"Athena 9999.0.0 is available."_s));
        QCOMPARE(m_store->newRelease().value(u"url"_s), u"https://github.com/niruxx/Athena/releases/tag/v9999.0.0"_s);
        QVERIFY(shows(u"View Release"_s));
    }

    // Home opens before the catalog has loaded, and has to notice it.
    void suggestedOnHome()
    {
        open(u"home"_s);
        QTRY_VERIFY(shows(u"Suggested applications"_s));
    }

    void categories()
    {
        open(u"discover"_s);
        // "12 of 34 applications". The computer's own catalog counts too.
        const auto filtered = [this] {
            const auto texts = visible("QQuickText");
            return std::any_of(texts.cbegin(), texts.cend(), [](const QQuickItem *item) {
                return QRegularExpression(u"^[\\d,.]+ of [\\d,.]+ applications$"_s).match(item->property("text").toString()).hasMatch();
            });
        };
        QTRY_VERIFY(!filtered());
        DO(click(u"Graphics"_s));
        QTRY_VERIFY(filtered());
        DO(click(u"All"_s));
        QTRY_VERIFY(!filtered());
    }

    // Pages of sections stay in the middle, with their title above them.
    void pagesAreCentered()
    {
        m_window->resize(2200, 900);
        for (const auto &[page, text] : {std::pair(u"tools"_s, u"Storage and recovery"_s), std::pair(u"flatpak"_s, u"Installed applications"_s)}) {
            open(page);
            QTRY_VERIFY(shows(text));
            const auto *section = findText(text)->parentItem()->parentItem();
            const auto *area = findText(text);
            while (area && !area->inherits("QQuickScrollView")) {
                area = area->parentItem();
            }
            QVERIFY(area);
            const qreal left = section->mapToItem(area, QPointF()).x();
            const qreal right = area->width() - left - section->width();
            QVERIFY2(left > 100 && qAbs(left - right) < 2, qPrintable(QStringLiteral("%1 %2").arg(left).arg(right)));
        }
        m_window->resize(1366, 900);
    }

    void rowMenu()
    {
        open(u"installed"_s);
        const auto menu = [this](const QString &package, const QString &entry) {
            QQuickItem *row = nullptr;
            const auto find = [&] {
                row = nullptr;
                // In the list, not in the panel beside it.
                for (auto *item : visible("QQuickText")) {
                    row = item->property("text").toString() == package && item->mapToScene({}).x() < 500 ? item : row;
                }
                return row != nullptr;
            };
            QTRY_VERIFY2(find(), qPrintable(package));
            press(row, Qt::RightButton);
            click(entry);
        };
        DO(menu(u"systemd"_s, u"Remove…"_s));
        QTRY_COMPARE(m_transactions->phase(), Transactions::Confirming);
        QCOMPARE(m_transactions->commands(), QStringList({u"pkexec pacman -Rs --noconfirm systemd"_s}));
        m_transactions->cancel();
        QTest::qWait(400);
        DO(menu(u"bash"_s, u"Reinstall…"_s));
        DO(confirm());
        QCOMPARE(privileged(), QStringList({u"pacman -S --noconfirm bash"_s}));
        DO(menu(u"mesa"_s, u"Update System…"_s));
        DO(confirm());
        QCOMPARE(privileged().last(), u"pacman -Syu --noconfirm"_s);
        DO(menu(u"systemd"_s, u"Select"_s));
        QCOMPARE(m_store->installed()->checkedCount(), 1);
        DO(menu(u"systemd"_s, u"Deselect"_s));
        QCOMPARE(m_store->installed()->checkedCount(), 0);
        const auto selectTwo = [&] {
            DO(menu(u"systemd"_s, u"Select"_s));
            DO(menu(u"bash"_s, u"Select"_s));
            QCOMPARE(m_store->installed()->checkedCount(), 2);
        };
        // The button, the shortcut and the menu.
        DO(selectTwo());
        DO(click(u"Clear All Selected"_s));
        QCOMPARE(m_store->installed()->checkedCount(), 0);
        DO(selectTwo());
        QTest::keyClick(m_window, Qt::Key_A, Qt::ControlModifier | Qt::ShiftModifier);
        QCOMPARE(m_store->installed()->checkedCount(), 0);
        DO(selectTwo());
        DO(menu(u"mesa"_s, u"Clear All Selected"_s));
        QCOMPARE(m_store->installed()->checkedCount(), 0);
        DO(menu(u"systemd"_s, u"Copy Name"_s));
        QCOMPARE(QGuiApplication::clipboard()->text(), u"systemd"_s);
        DO(menu(u"systemd"_s, u"Download…"_s));
        QTRY_VERIFY(shows(u"Packages Only…"_s));
        DO(click(u"Cancel"_s));
        DO(menu(u"systemd"_s, u"Details"_s));
        QTRY_VERIFY(m_window->title().startsWith(u"systemd"_s));
    }

    void suggestionsAndOtherSources()
    {
        open(u"search"_s);
        QQuickItem *field = nullptr;
        QTRY_VERIFY(field = qobject_cast<QQuickItem *>(m_window->activeFocusItem()));
        for (const char key : {'k', 'r', 'i', 't'}) {
            QTest::keyClick(m_window, key);
        }
        DO(click(u"Krita Example"_s));
        // From the catalog: two branches of one application.
        QQuickItem *picker = nullptr;
        QTRY_VERIFY((picker = control("QQuickComboBox", u"Install from"_s)) && picker->isEnabled());
        QCOMPARE(picker->property("count").toInt(), 2);
        const int beta = picker->property("displayText").toString().contains("beta"_L1) ? 0 : 1;
        press(picker);
        QTest::qWait(300);
        if (beta == 1) {
            QTest::keyClick(m_window, Qt::Key_Down);
        }
        QTest::keyClick(m_window, Qt::Key_Return);
        QTRY_VERIFY2(picker->property("displayText").toString().contains("beta"_L1), qPrintable(picker->property("displayText").toString()));
        DO(click(u"Install"_s));
        QTRY_COMPARE_WITH_TIMEOUT(m_transactions->phase(), Transactions::Confirming, 10000);
        QVERIFY2(m_transactions->commands().join(u' ').contains("app/org.example.Krita/x86_64/beta"_L1), qPrintable(m_transactions->commands().join(u' ')));
    }
    // The same name from pacman and the AUR.
    void anotherSource()
    {
        ONLY_ON_ARCH;
        push(u"DetailsPage"_s, {{u"record"_s, QVariantMap{{u"source"_s, m_store->sourceIndex(u"pacman"_s)}, {u"sourceKey"_s, u"pacman"_s}, {u"name"_s, u"gimp"_s}}}});
        QQuickItem *picker = nullptr;
        QTRY_VERIFY((picker = control("QQuickComboBox", u"Install from"_s)) && picker->isEnabled());
        QSignalSpy review(m_transactions, &Transactions::aurReviewRequested);
        press(picker);
        QTest::qWait(300);
        for (int i = 0; i < 3 && !picker->property("displayText").toString().startsWith("AUR"_L1); ++i) {
            QTest::keyClick(m_window, Qt::Key_Down);
            QTest::qWait(50);
            if (i == picker->property("count").toInt() - 2) {
                break;
            }
        }
        QTest::keyClick(m_window, Qt::Key_Return);
        QTRY_VERIFY2(picker->property("displayText").toString().startsWith("AUR"_L1), qPrintable(picker->property("displayText").toString()));
        DO(click(u"Install"_s));
        QTRY_COMPARE(review.count(), 1);
        QCOMPARE(review.first().first().toStringList(), QStringList({u"gimp"_s}));
        QCOMPARE(privileged(), QStringList());
    }

    void managedElsewhere()
    {
        push(u"DetailsPage"_s, {{u"record"_s, find(m_store->installed(), u"org.kde.krita"_s)}});
        DO(click(u"More"_s));
        DO(click(u"Edit Permissions and Data…"_s));
        QTRY_VERIFY(shows(u"Grant access"_s));
        if (m_store->sourceIndex(u"snap"_s) >= 0) {
            push(u"DetailsPage"_s, {{u"record"_s, find(m_store->installed(), u"hello-world"_s)}});
            DO(click(u"More"_s));
            DO(click(u"Manage Snap…"_s));
            QTRY_VERIFY(shows(u"Revert…"_s) || shows(u"Disable…"_s) || shows(u"Switch…"_s) || m_window->title().contains("hello"_L1, Qt::CaseInsensitive));
        }
    }

    void groups()
    {
        push(u"GroupPage"_s, {{u"title"_s, u"example-group"_s}, {u"source"_s, m_store->sourceIndex(u"pacman"_s)}, {u"id"_s, u"example-group"_s}});
        DO(click(u"Install Missing…"_s));
        DO(confirm());
        QVERIFY(find(m_store->installed(), u"gimp"_s).value(u"installed"_s).toBool());
        QCOMPARE(privileged(), QStringList({u"pacman -S --noconfirm gimp"_s}));
        QTest::keyClick(m_window, Qt::Key_Escape);

        open(u"installed"_s);
        QQuickItem *groups = nullptr;
        QTRY_VERIFY(groups = control("QQuickComboBox", u"Package group"_s));
        press(groups);
        QTest::qWait(300);
        QTest::keyClick(m_window, Qt::Key_Down);
        QTest::keyClick(m_window, Qt::Key_Return);
        DO(click(u"Remove All Installed in Group…"_s));
        DO(confirm());
        QCOMPARE(privileged().last(), u"pacman -Rs --noconfirm bash gimp vlc"_s);
        QCOMPARE(m_store->installed()->find(u"vlc"_s), -1);
        QVERIFY(m_store->installed()->find(u"mesa"_s) >= 0);
        // Back to all groups.
        press(groups);
        QTest::qWait(300);
        QTest::keyClick(m_window, Qt::Key_Up);
        QTest::keyClick(m_window, Qt::Key_Return);
    }

    void otherVersions()
    {
        ONLY_ON_ARCH;
        const QString file = Environment::state("cache") + u"/vlc-3.0.20-1-x86_64.pkg.tar.zst"_s;
        QDir().mkpath(Environment::state("cache"));
        Environment::write(file, "x");
        openDialog(u"VersionsDialog"_s, {{u"name"_s, u"vlc"_s}});
        QTRY_VERIFY(shows(u"3.0.20-1"_s));
        DO(click(u"Install…"_s));
        DO(confirm());
        QCOMPARE(privileged(), QStringList({u"pacman -U --noconfirm -- "_s + file}));
        QCOMPARE(find(m_store->installed(), u"vlc"_s).value(u"installedVersion"_s), u"3.0.20-1"_s);
    }

    void downloads()
    {
        const QString folder = QDir::homePath() + u"/Downloads here"_s;
        QDir().mkpath(folder);
        openDialog(u"DownloadDialog"_s, {{u"records"_s, QVariantList{find(m_store->installed(), u"vlc"_s)}}});
        DO(click(u"Packages Only…"_s));
        QObject *chooser = nullptr;
        for (auto *object : m_window->findChildren<QObject *>()) {
            chooser = object->inherits("QQuickFolderDialog") && object->property("visible").toBool() ? object : chooser;
        }
        QVERIFY(chooser);
        chooser->setProperty("selectedFolder", QUrl::fromLocalFile(folder));
        QVERIFY(QMetaObject::invokeMethod(chooser, "accept"));
        // There's no window manager here to give the focus back.
        m_window->requestActivate();
        QVERIFY(QTest::qWaitForWindowActive(m_window));
        DO(settle());
        QCOMPARE(privileged(), QStringList({u"pacman -Sw --noconfirm --nodeps --nodeps vlc"_s}));
        QCOMPARE(QDir(folder).entryList(QDir::Files), QStringList({u"vlc-3.0.21.1-1-x86_64.pkg.tar.zst"_s}));
    }

    void withoutAsking()
    {
        const QString logs = QDir::homePath() + u"/logs"_s;
        auto *settings = Settings::instance();
        settings->set(u"skipConfirmations"_s, true);
        settings->set(u"closeOnSuccess"_s, true);
        settings->set(u"logFolder"_s, logs);
        settings->set(u"logLevel"_s, u"debug"_s);
        QSignalSpy finished(m_transactions, &Transactions::finished);
        m_transactions->perform(u"remove"_s, {find(m_store->installed(), u"vlc"_s)});
        QTRY_COMPARE_WITH_TIMEOUT(finished.count(), 1, 20000);
        QCOMPARE(finished.first().first().toBool(), true);
        QCOMPARE(m_transactions->phase(), Transactions::Idle);
        QFile log(logs + u"/athena.log"_s);
        QVERIFY(log.open(QIODevice::ReadOnly));
        const QByteArray text = log.readAll();
        QVERIFY2(text.contains("pacman -Rs --noconfirm vlc") && text.contains("removing vlc"), text.constData());
        QTRY_VERIFY(idle());
        // With a page to go back to, Escape still closes a dialog first.
        push(u"GroupsPage"_s);
        // A failure stays on screen, and is logged at every level.
        settings->set(u"logLevel"_s, u"error"_s);
        Environment::write(Environment::state("fail"), "pacman -Rs --noconfirm\n");
        m_transactions->perform(u"remove"_s, {find(m_store->installed(), u"bash"_s)});
        QTRY_COMPARE_WITH_TIMEOUT(finished.count(), 2, 20000);
        QCOMPARE(m_transactions->phase(), Transactions::Finished);
        QVERIFY(log.readAll().contains("conflicting files"));
        QTRY_VERIFY(idle());
        // The AUR still asks.
        if (m_store->sourceIndex(u"aur"_s) >= 0) {
            m_transactions->close();
            QSignalSpy review(m_transactions, &Transactions::aurReviewRequested);
            m_transactions->perform(u"update"_s, {find(m_store->updates(), u"example-git"_s)});
            QTRY_COMPARE(review.count(), 1);
            QCOMPARE(Environment::calls(u"makepkg"_s), QStringList());
            // It has the keyboard, though another window just closed.
            QTRY_VERIFY(shows(u"Mark This File Reviewed"_s));
            QTest::qWait(500);
            QTest::keyClick(m_window, Qt::Key_Escape);
            QTRY_VERIFY(!shows(u"Mark This File Reviewed"_s));
            QVERIFY(!m_window->title().startsWith(u"Installed"_s));
        }
    }

    // One snapshot for a whole batch, its AUR part included.
    void snapshotsComeFirst()
    {
        Settings::instance()->set(u"snapshotBeforeTransactions"_s, true);
        const QVariantList vlc{find(m_store->installed(), u"vlc"_s)};
        if (QStandardPaths::findExecutable(u"timeshift"_s).isEmpty()) {
            m_transactions->perform(u"remove"_s, vlc);
            QTRY_COMPARE(m_transactions->phase(), Transactions::Confirming);
            m_transactions->confirm();
            QTRY_COMPARE_WITH_TIMEOUT(m_transactions->phase(), Transactions::Finished, 10000);
            QVERIFY(!m_transactions->ok());
            QVERIFY(m_transactions->message().contains("Nothing was started"_L1));
            QCOMPARE(privileged(), QStringList());
            m_transactions->close();
            QTRY_VERIFY(idle());
        }

        QVERIFY(QFile::link(QStringLiteral(FAKE_BIN) + u"/fake"_s, tools(u"snapper"_s)));
        const auto snapshots = [] { return privileged().filter(u"snapper"_s).size(); };
        const bool aur = m_store->sourceIndex(u"aur"_s) >= 0;
        QSignalSpy review(m_transactions, &Transactions::aurReviewRequested);
        const auto updateAll = [&] {
            QFile::remove(Environment::state("state.json"));
            m_store->reload();
            QTRY_VERIFY_WITH_TIMEOUT(idle(), 20000);
            QFile::remove(Environment::state("calls.log"));
            review.clear();
            m_transactions->updateAll();
            QTRY_COMPARE_WITH_TIMEOUT(m_transactions->phase(), Transactions::Confirming, 10000);
            m_transactions->confirm();
            if (aur) {
                QTRY_COMPARE_WITH_TIMEOUT(review.count(), 1, 20000);
            } else {
                QTRY_COMPARE_WITH_TIMEOUT(m_transactions->phase(), Transactions::Finished, 20000);
                m_transactions->close();
            }
            QTRY_VERIFY_WITH_TIMEOUT(idle(), 20000);
            QVERIFY2(privileged().value(0).startsWith("snapper --config root create"_L1), qPrintable(privileged().join(u'\n')));
            QCOMPARE(privileged().value(1), u"pacman -Syu --noconfirm"_s);
            QCOMPARE(Environment::calls(u"flatpak update"_s).size(), 1);
            QCOMPARE(snapshots(), 1);
        };
        DO(updateAll());
        if (aur) {
            // The review opened by itself; the build shares the snapshot.
            QCOMPARE(review.first().first().toStringList(), QStringList({u"example-git"_s}));
            DO(click(u"Mark This File Reviewed"_s));
            DO(click(u"Mark This File Reviewed"_s));
            DO(click(u"Approve and Build"_s));
            DO(settle());
            QCOMPARE(Environment::calls(u"makepkg"_s).size(), 1);
            QCOMPARE(snapshots(), 1);
            QCOMPARE(m_store->updates()->count(), 0);
            // Left at the review, the batch is over: what comes next is a
            // transaction of its own.
            DO(updateAll());
            QTRY_VERIFY(findText(u"Mark This File Reviewed"_s));
            DO(click(u"Cancel"_s));
        }
        m_transactions->perform(u"remove"_s, vlc);
        DO(confirm());
        QCOMPARE(snapshots(), 2);
    }

    void snapshotTools()
    {
        QVERIFY(QFile::link(QStringLiteral(FAKE_BIN) + u"/fake"_s, tools(u"snapper"_s)));
        push(u"SnapshotsPage"_s);
        DO(click(u"Take…"_s));
        DO(confirm());
        QVERIFY(privileged().last().startsWith("snapper --config root create"_L1));
        DO(click(u"List"_s));
        QTRY_VERIFY(shows(u"1 · 2026-11-24"_s));
        for (const auto &[button, command] : {std::pair(u"Undo Changes…"_s, u"undochange 1..0"_s), std::pair(u"Rollback…"_s, u"rollback 1"_s), std::pair(u"Delete…"_s, u"delete 1"_s)}) {
            const auto before = privileged().size();
            DO(click(button));
            QTRY_VERIFY(shows(u"Continue"_s));
            QCOMPARE(privileged().size(), before);
            DO(click(u"Continue"_s));
            DO(settle());
            QCOMPARE(privileged().last(), u"snapper --config root "_s + command);
        }
    }

    void buildToolsAreOffered()
    {
        ONLY_ON_ARCH;
        // Everything but git.
        const QByteArray path = qgetenv("PATH");
        QTemporaryDir folder;
        for (const QString &name : QDir(QStringLiteral(FAKE_BIN)).entryList(QDir::Files)) {
            if (name != "git"_L1) {
                QFile::link(QStringLiteral(FAKE_BIN) + u'/' + name, folder.filePath(name));
            }
        }
        const auto restore = qScopeGuard([&] { qputenv("PATH", path); });
        qputenv("PATH", folder.path().toUtf8() + ':' + tools(QString()).toUtf8());
        push(u"BuildToolsPage"_s);
        DO(click(u"Review and Install…"_s));
        DO(click(u"Install Build Tools…"_s));
        DO(confirm());
        QCOMPARE(privileged(), QStringList({u"pacman -S --noconfirm base-devel git"_s}));
    }

    void ranksMirrors()
    {
        ONLY_ON_ARCH;
        QVERIFY(QFile::link(QStringLiteral(FAKE_BIN) + u"/fake"_s, tools(u"reflector"_s)));
        push(u"BuildToolsPage"_s);
        DO(click(u"Preview…"_s));
        DO(click(u"Save Mirror List…"_s));
        DO(confirm());
        QCOMPARE(privileged().size(), 2);
        QVERIFY(privileged()[0].startsWith("cp -- /etc/pacman.d/mirrorlist /etc/pacman.d/mirrorlist.athena-"_L1));
        QVERIFY(privileged()[1].startsWith("install -m644 -- "_L1) && privileged()[1].endsWith(" /etc/pacman.d/mirrorlist"_L1));
    }

    void repositories()
    {
        ONLY_ON_ARCH;
        open(u"repositories"_s);
        QQuickItem *toggle = nullptr;
        QTRY_VERIFY_WITH_TIMEOUT(toggle = control("QQuickSwitch", u"extra"_s), 10000);
        press(toggle);
        QTRY_COMPARE(privileged(), QStringList({u"tee /etc/pacman.conf"_s}));
        const auto written = [] {
            QFile file(Environment::state("written"));
            return file.open(QIODevice::ReadOnly) ? QString::fromUtf8(file.readAll()) : QString();
        };
        QTRY_VERIFY(written().contains("#[extra]"_L1));
        QTest::qWait(500);
        DO(clickFirst(u"Add…"_s));
        DO(enter(u"Repository name"_s, u"mine"_s));
        QVERIFY(!findText(u"Add"_s)->isEnabled());
        DO(enter(u"Server URL"_s, u"https://example.org/repo"_s));
        DO(click(u"Add"_s));
        QTRY_VERIFY(written().contains("[mine]\nServer = https://example.org/repo"_L1));
        QTRY_VERIFY(!shows(u"Server URL"_s));
        DO(click(u"Update Package Lists"_s));
        DO(confirm());
        QCOMPARE(privileged().last(), u"pacman -Sy --noconfirm"_s);
    }

    void cleaningUp()
    {
        push(u"CleanupPage"_s);
        DO(click(u"Clean…"_s));
        DO(click(u"Clean"_s));
        DO(settle());
        QCOMPARE(privileged().size(), 1);
        DO(clickFirst(u"Inspect…"_s));
        if (arch()) {
            QTRY_VERIFY(shows(u"orphan"_s));
        }
        DO(click(u"Remove"_s));
        DO(settle());
        if (arch()) {
            QCOMPARE(privileged(), QStringList({u"pacman -Sc --noconfirm"_s, u"pacman -R --noconfirm orphan"_s}));
        }
    }

    void flatpakDataAndAccess()
    {
        const QString data = QDir::homePath() + u"/.var/app/org.example.Gone"_s;
        QDir().mkpath(data);
        Environment::write(data + u"/file"_s, "x");
        open(u"flatpak"_s);
        m_store->packagesChanged();
        QTRY_VERIFY_WITH_TIMEOUT(shows(u"org.example.Gone"_s), 10000);
        DO(click(u"Remove…"_s));
        QVERIFY(QFile::exists(data));
        DO(click(u"Delete"_s));
        QTRY_VERIFY(!QFile::exists(data));

        push(u"FlatpakAppPage"_s, {{u"app"_s, u"org.kde.krita"_s}, {u"title"_s, u"Krita"_s}, {u"icon"_s, QString()}});
        QQuickItem *field = nullptr;
        QTRY_VERIFY(field = control("QQuickTextField", u"Value"_s));
        // It's at the end of a long page.
        for (auto *item = field->parentItem(); item; item = item->parentItem()) {
            if (item->inherits("QQuickFlickable")) {
                item->setProperty("contentY", item->property("contentHeight").toDouble() - item->height());
                break;
            }
        }
        QTest::qWait(300);
        DO(enter(u"Value"_s, u"~/Documents:ro"_s));
        DO(click(u"Grant"_s));
        QTRY_VERIFY(!Environment::calls(u"--filesystem=~/Documents:ro"_s).isEmpty());
        QVERIFY(Environment::calls(u"--filesystem=~/Documents:ro"_s).first().contains("--user"_L1));
    }

    void appsFromABackup()
    {
        const auto call = [](const QString &method, const QJsonObject &args) { return Bridge::callBlocking(method, args); };
        QDir().mkpath(QDir::homePath() + u"/.config/example"_s);
        const QString backup = QDir::homePath() + u"/apps.tar.gz"_s;
        QFile::remove(backup);
        QCOMPARE(call(u"backup_create"_s, {{u"paths"_s, QJsonArray{u".config"_s}}, {u"destination"_s, backup}, {u"compressed"_s, true}}).error, QString());
        m_transactions->perform(u"remove"_s, {find(m_store->installed(), u"vlc"_s)});
        DO(confirm());
        const auto missing = call(u"backup_packages"_s, {{u"path"_s, backup}});
        QCOMPARE(missing.error, QString());
        QCOMPARE(missing.value.toArray().size(), 1);
        push(u"MissingPackagesPage"_s, {{u"packages"_s, missing.value.toArray().toVariantList()}});
        QTest::qWait(500);
        QVERIFY(!findText(u"Install Selected…"_s)->isEnabled());
        QQuickItem *row = nullptr;
        for (auto *item : visible("QQuickCheckDelegate")) {
            row = item;
        }
        QVERIFY(row && row->property("text").toString().startsWith("vlc"_L1));
        press(row);
        DO(click(u"Install Selected…"_s));
        DO(confirm());
        QVERIFY(m_store->installed()->find(u"vlc"_s) >= 0);
    }

    void sourceSupport()
    {
        openDialog(u"PreferencesDialog"_s);
        DO(click(u"Sources"_s));
        QTRY_VERIFY(shows(u"Flatpak support"_s));
        // Flatpak's; Snap's is below it.
        DO(clickFirst(u"Remove…"_s));
        QTRY_COMPARE_WITH_TIMEOUT(m_transactions->phase(), Transactions::Confirming, 10000);
        QVERIFY(m_transactions->destructive());
        QVERIFY2(m_transactions->commands().join(u' ').endsWith("flatpak"_L1), qPrintable(m_transactions->commands().join(u' ')));
    }
};

int main(int argc, char *argv[])
{
    return runTest<FeaturesTest>(argc, argv, [] {
        const QString tools = qEnvironmentVariable("PATH").section(u':', 1, 1);
        if (qEnvironmentVariableIsSet("ATHENA_TEST_NOTHING")) {
            qputenv("PATH", tools.toUtf8());
            return;
        }
        for (const QString &name : {u"cp"_s}) {
            QFile::link(u"/usr/bin/"_s + name, tools + u'/' + name);
        }
        Environment::write(qEnvironmentVariable("XDG_CONFIG_HOME") + u"/athenarc"_s, "[General]\nimported-gsettings=true\nsetup-complete=true\ncheck-releases=true\ncolor-scheme=athena\n");
        // One application in the catalog, in two branches.
        const QString folder = qEnvironmentVariable("XDG_DATA_HOME") + u"/flatpak/appstream/flathub/x86_64/active"_s;
        QDir().mkpath(folder);
        Environment::write(folder + u"/appstream.xml"_s, R"(<components version="0.8" origin="flatpak">
<component type="desktop-application"><id>org.kde.digikam</id><name>digiKam Example</name><summary>Photos</summary><categories><category>Graphics</category></categories><bundle type="flatpak">app/org.kde.digikam/x86_64/stable</bundle></component>
<component type="desktop-application"><id>org.example.Krita</id><name>Krita Example</name><summary>Paint</summary><bundle type="flatpak">app/org.example.Krita/x86_64/stable</bundle></component>
<component type="desktop-application"><id>org.example.Krita</id><name>Krita Example</name><summary>Paint</summary><bundle type="flatpak">app/org.example.Krita/x86_64/beta</bundle></component>
</components>)");
        if (QProcess::execute(tools + u"/python3"_s, {u"-c"_s, u"import gzip,sys; gzip.open(sys.argv[1]+'.gz','wb').write(open(sys.argv[1],'rb').read())"_s, folder + u"/appstream.xml"_s}) != 0) {
            qFatal("Couldn't write a catalog");
        }
    });
}
#include "tst_features.moc"
