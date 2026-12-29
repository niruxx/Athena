// Every page and dialog loads without a warning.
#include "applicationtest.h"

#include <QAccessible>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlExpression>
#include <QQuickItem>
#include <QRegularExpression>

// ctest runs the rows in parts, side by side.
#define ONLY_IN_PART(number)                                                                                                                                   \
    if (const int parts = qEnvironmentVariableIntValue("ATHENA_TEST_PARTS"); parts > 0 && number % parts != qEnvironmentVariableIntValue("ATHENA_TEST_PART"))   \
    QSKIP("Another part's")
#define SKIP_OTHER_PARTS                                                                                                                                       \
    static int row = 0;                                                                                                                                        \
    if (const int parts = qEnvironmentVariableIntValue("ATHENA_TEST_PARTS"); parts > 0 && row++ % parts != qEnvironmentVariableIntValue("ATHENA_TEST_PART"))   \
    QSKIP("Another part's")

class PagesTest : public ApplicationTest
{
    Q_OBJECT

    // What a screen reader couldn't announce.
    static QStringList unnamed(QQuickItem *item)
    {
        QStringList found;
        if (!item->isVisible()) {
            return found;
        }
        if (auto *accessible = QAccessible::queryAccessibleInterface(item)) {
            static const QList<QAccessible::Role> controls{QAccessible::Button, QAccessible::CheckBox, QAccessible::RadioButton, QAccessible::ComboBox, QAccessible::EditableText, QAccessible::SpinBox, QAccessible::Slider, QAccessible::ListItem, QAccessible::PageTab};
            // The label around a selectable text has the name.
            const bool inLabel = item->parentItem() && QByteArray(item->parentItem()->metaObject()->className()).startsWith("SelectableLabel");
#if QT_VERSION < QT_VERSION_CHECK(6, 10, 0)
            // Qt 6.8's own controls don't pass their text on.
            const bool hasText = !item->property("text").toString().isEmpty();
#else
            const bool hasText = false;
#endif
            if (item->isEnabled() && !inLabel && !hasText && controls.contains(accessible->role()) && accessible->text(QAccessible::Name).isEmpty()) {
                QString path;
                for (auto *i = item; i && path.count(u'<') < 5; i = i->parentItem()) {
                    path += QString::fromLatin1(i->metaObject()->className()).section(u'_', 0, 0) + u'<';
                }
                found.append(path);
            }
        }
        for (auto *child : item->childItems()) {
            found += unnamed(child);
        }
        return found;
    }

private Q_SLOTS:
    void init()
    {
        // Problems in Athena's own files. There's no network for images here.
        QTest::failOnWarning(QRegularExpression(u"niruxx/athena/(?!.*Image unavailable)"_s));
    }

    void opens_data()
    {
        QTest::addColumn<QString>("how");
        QTest::addColumn<QString>("type");
        QTest::addColumn<QVariantMap>("properties");
        for (const char *page : {"home", "discover", "search", "installed", "updates", "history", "repositories", "flatpak", "snap", "arch", "tools", "news"}) {
            QTest::newRow(page) << u"page"_s << QString::fromLatin1(page) << QVariantMap();
        }
        const QVariantMap krita{{u"app"_s, u"org.kde.krita"_s}, {u"title"_s, u"Krita"_s}};
        for (const char *page : {"GroupsPage", "CleanupPage", "BackupPage", "TransferPage", "SnapshotsPage"}) {
            QTest::newRow(page) << u"push"_s << QString::fromLatin1(page) << QVariantMap();
        }
        QTest::newRow("SnapAppPage") << u"push"_s << u"SnapAppPage"_s << QVariantMap{{u"name"_s, u"hello-world"_s}, {u"title"_s, u"Hello"_s}, {u"icon"_s, QString()}};
        QTest::newRow("FlatpakAppPage") << u"push"_s << u"FlatpakAppPage"_s << krita;
    }
    void opens()
    {
        SKIP_OTHER_PARTS;
        QFETCH(QString, how);
        QFETCH(QString, type);
        QFETCH(QVariantMap, properties);
        if (how == "page"_L1) {
            Q_EMIT m_store->pageRequested(type);
        } else {
            QVERIFY(QMetaObject::invokeMethod(m_window, how.toLatin1().constData(), Q_ARG(QString, type), Q_ARG(QVariant, properties)));
        }
        QTest::qWait(700);
        QCOMPARE(unnamed(m_window->contentItem()).join(u'\n'), QString());
        QTest::keyClick(m_window, Qt::Key_Escape);
        QTest::qWait(300);
    }

    void dialogsClose_data()
    {
        QTest::addColumn<QVariantMap>("properties");
        QTest::addColumn<QString>("button");
        for (const char *dialog : {"PreferencesDialog", "ShortcutsDialog", "AboutDialog", "MirrorDialog"}) {
            QTest::newRow(dialog) << QVariantMap() << u"Close"_s;
        }
        QTest::newRow("SetupDialog") << QVariantMap() << u"Skip"_s;
        QTest::newRow("MessageDialog") << QVariantMap{{u"title"_s, u"Title"_s}, {u"text"_s, u"Text"_s}} << u"Close"_s;
        QTest::newRow("PreviewDialog") << QVariantMap{{u"title"_s, u"Title"_s}, {u"text"_s, u"Text"_s}, {u"verb"_s, u"Do It"_s}} << u"Cancel"_s;
        QTest::newRow("DownloadDialog") << QVariantMap{{u"records"_s, QVariantList{find(m_store->installed(), u"mesa"_s)}}} << u"Cancel"_s;
        QTest::newRow("AddRepositoryDialog") << QVariantMap{{u"source"_s, m_store->sourceIndex(u"pacman"_s)}} << u"Cancel"_s;
        QTest::newRow("ScreenshotDialog") << QVariantMap{{u"screenshots"_s, QStringList({u"https://example.org/1.png"_s, u"https://example.org/2.png"_s})}} << u"Close"_s;
        QTest::newRow("BuildFilesDialog") << QVariantMap{{u"name"_s, u"mesa"_s}} << u"Close"_s;
        QTest::newRow("AurReviewDialog") << QVariantMap{{u"names"_s, QStringList({u"example-git"_s})}} << u"Cancel"_s;
        QTest::newRow("VersionsDialog") << QVariantMap{{u"name"_s, u"mesa"_s}} << u"Close"_s;
    }
    void dialogsClose()
    {
        SKIP_OTHER_PARTS;
        QFETCH(QVariantMap, properties);
        QFETCH(QString, button);
        QVariant dialog;
        QVERIFY(QMetaObject::invokeMethod(m_window, "dialog", Q_RETURN_ARG(QVariant, dialog), Q_ARG(QString, QString::fromLatin1(QTest::currentDataTag())), Q_ARG(QVariant, properties)));
        const QPointer<QObject> popup = dialog.value<QObject *>();
        QVERIFY(popup);
        QTRY_VERIFY(popup->property("opened").toBool());
        QTest::qWait(300);
        QCOMPARE(unnamed(popup->property("contentItem").value<QQuickItem *>()).join(u'\n'), QString());
        auto *item = findText(button);
        QVERIFY(item);
        press(item);
        QTRY_VERIFY(!popup || !popup->property("visible").toBool());
    }

    // Through every step and back, with the mouse and the arrow keys.
    void setup()
    {
        ONLY_IN_PART(2);
        Settings::instance()->set(u"setupComplete"_s, false);
        QVariant dialog;
        QVERIFY(QMetaObject::invokeMethod(m_window, "dialog", Q_RETURN_ARG(QVariant, dialog), Q_ARG(QString, u"SetupDialog"_s), Q_ARG(QVariant, QVariantMap())));
        const QPointer<QObject> popup = dialog.value<QObject *>();
        QVERIFY(popup);
        QTRY_VERIFY(popup->property("opened").toBool());
        const auto reaches = [&](int step, const QString &title) {
            return QTest::qWaitFor([&] { return popup->property("shownStep").toInt() == step && findText(title); }) && popup->property("step").toInt() == step;
        };
        const auto click = [this](const QString &text) {
            QQuickItem *item = nullptr;
            QTRY_VERIFY2(item = findText(text), qPrintable(text));
            press(item);
        };
        QVERIFY(reaches(0, u"Welcome to Athena"_s));
        click(u"Get Started"_s);
        QVERIFY(reaches(1, u"Choose your sources"_s));
        QTest::keyClick(m_window, Qt::Key_Right);
        QVERIFY(reaches(2, u"Make it yours"_s));
        QTest::keyClick(m_window, Qt::Key_Left);
        QVERIFY(reaches(1, u"Choose your sources"_s));
        // Faster than the steps can follow.
        QTest::keyClick(m_window, Qt::Key_Right);
        QTest::keyClick(m_window, Qt::Key_Right);
        QVERIFY(reaches(3, u"Ready to go"_s));
        click(u"Back"_s);
        QVERIFY(reaches(2, u"Make it yours"_s));
        click(u"Continue"_s);
        QVERIFY(reaches(3, u"Ready to go"_s));
        QVERIFY(!Settings::instance()->flag(u"setupComplete"_s));
        click(u"Finish Setup"_s);
        QTRY_VERIFY(!popup || !popup->property("visible").toBool());
        QVERIFY(Settings::instance()->flag(u"setupComplete"_s));
    }

    // Athena's own title bar works with a dialog open, as the desktop's would.
    void windowButtons()
    {
        ONLY_IN_PART(0);
        const auto button = [this](const QString &name) {
            QList<QQuickItem *> items{m_window->contentItem()};
            while (!items.isEmpty()) {
                auto *item = items.takeLast();
                if (!item->isVisible()) {
                    continue;
                }
                const auto *accessible = item->inherits("QQuickAbstractButton") ? QAccessible::queryAccessibleInterface(item) : nullptr;
                if (accessible && accessible->text(QAccessible::Name) == name) {
                    return item;
                }
                items += item->childItems();
            }
            return static_cast<QQuickItem *>(nullptr);
        };
        QVariant dialog;
        QVERIFY(QMetaObject::invokeMethod(m_window, "dialog", Q_RETURN_ARG(QVariant, dialog), Q_ARG(QString, u"AboutDialog"_s), Q_ARG(QVariant, QVariantMap())));
        const QPointer<QObject> popup = dialog.value<QObject *>();
        QTRY_VERIFY(popup && popup->property("opened").toBool());
        QVERIFY(m_window->flags().testFlag(Qt::FramelessWindowHint));
        QVERIFY(button(u"Maximize"_s));
        press(button(u"Maximize"_s));
        QTRY_COMPARE(m_window->visibility(), QWindow::Maximized);
        QTRY_VERIFY(button(u"Restore"_s));
        press(button(u"Restore"_s));
        QTRY_COMPARE(m_window->visibility(), QWindow::Windowed);
        QVERIFY(popup && popup->property("opened").toBool());
        QMetaObject::invokeMethod(popup, "close");
        QTRY_VERIFY(!popup || !popup->property("visible").toBool());
        // The empty space beside the menus takes the mouse, to move the window and to maximize it.
        const auto doubleClick = [this] { QTest::mouseDClick(m_window, Qt::LeftButton, {}, QPoint(m_window->width() * 3 / 4, 20)); };
        doubleClick();
        QTRY_COMPARE(m_window->visibility(), QWindow::Maximized);
        doubleClick();
        QTRY_COMPARE(m_window->visibility(), QWindow::Windowed);
        press(button(u"Close Window"_s));
        QTRY_VERIFY(!m_window->isVisible());
        m_window->show();
        m_window->resize(1366, 900);
    }

    // However long the summaries, the buttons in a grid sit at the same height.
    void tileButtonsLineUp()
    {
        ONLY_IN_PART(0);
        const auto *context = qmlContext(m_window);
        const QString code = uR"(
            import QtQuick
            import io.github.niruxx.athena
            Row {
                Repeater {
                    model: ["", "Short", "A summary that is long enough to need two lines, and then to be cut off at the end of the second"]
                    AppTile {
                        required property string modelData
                        width: 300
                        app: ({name: "example", title: "Example", summary: modelData, offers: []})
                    }
                }
            })"_s;
        QQmlComponent component(context->engine());
        component.setData(code.toUtf8(), QUrl());
        const std::unique_ptr<QObject> object(component.create());
        auto *row = qobject_cast<QQuickItem *>(object.get());
        QVERIFY2(row, qPrintable(component.errorString()));
        row->setParentItem(m_window->contentItem());
        QTest::qWait(100);

        QList<qreal> bottoms;
        const auto tiles = row->childItems();
        for (QQuickItem *tile : tiles) {
            QList<QQuickItem *> items = tile->childItems();
            while (!items.isEmpty()) {
                auto *item = items.takeLast();
                if (item->inherits("QQuickAbstractButton")) {
                    bottoms << tile->height() - item->mapToItem(tile, QPointF(0, item->height())).y();
                } else {
                    items += item->childItems();
                }
            }
        }
        QCOMPARE(bottoms.size(), 3);
        const qreal padding = tiles.constFirst()->property("bottomPadding").toReal();
        for (const qreal bottom : std::as_const(bottoms)) {
            QVERIFY2(qAbs(bottom - padding) < 1, qPrintable(u"%1 from the bottom, not %2"_s.arg(bottom).arg(padding)));
        }
    }

    void settingsReachQml()
    {
        ONLY_IN_PART(0);
        const auto evaluate = [this](const QString &code) { return QQmlExpression(qmlContext(m_window), m_window, code).evaluate(); };
        QCOMPARE(evaluate(u"Settings.setupComplete"_s), true);
        QCOMPARE(evaluate(u"Settings.colorScheme"_s), u"athena"_s);
        QCOMPARE(evaluate(u"Settings['compactRows'] = true"_s), true);
        QVERIFY(Settings::instance()->flag(u"compactRows"_s));
        Settings::instance()->set(u"compactRows"_s, false);
        QCOMPARE(evaluate(u"Settings.compactRows"_s), false);
    }

    // Everything the shortcuts window lists for the whole application.
    void shortcuts()
    {
        ONLY_IN_PART(1);
        const auto type = [this](const QString &keys) {
            QTest::keySequence(m_window, QKeySequence(keys));
            QTest::qWait(300);
        };
        m_window->requestActivate();
        QVERIFY(QTest::qWaitForWindowActive(m_window));
        const QStringList pages{u"Software Home"_s, u"Discover"_s, u"Search"_s, u"Installed"_s, u"Updates"_s, u"History"_s};
        for (int i = 0; i < pages.size(); ++i) {
            type(u"Alt+%1"_s.arg(i + 1));
            QVERIFY2(m_window->title().startsWith(pages.at(i)), qPrintable(m_window->title()));
        }
        type(u"Alt+4"_s);
        type(u"Ctrl+F"_s);
        QVERIFY(m_window->activeFocusItem() && m_window->activeFocusItem()->inherits("QQuickTextInput"));
        for (const QString &keys : {u"Ctrl+R"_s, u"F5"_s}) {
            QSignalSpy loading(m_store, &Store::loadingChanged);
            type(keys);
            QTRY_VERIFY(loading.count() > 0);
            QTRY_VERIFY(idle());
        }
        QVERIFY(QMetaObject::invokeMethod(m_window, "push", Q_ARG(QString, u"CleanupPage"_s), Q_ARG(QVariant, QVariantMap())));
        QTest::qWait(500);
        QVERIFY(!m_window->title().startsWith(u"Installed"_s));
        type(u"Escape"_s);
        QTRY_VERIFY(m_window->title().startsWith(u"Installed"_s));
        for (const auto &[keys, title] : {std::pair(u"Ctrl+,"_s, u"Preferences"_s), std::pair(u"Ctrl+?"_s, u"Keyboard Shortcuts"_s)}) {
            type(keys);
            const auto popup = [&] {
                const auto dialogs = m_window->contentItem()->findChildren<QObject *>();
                return std::any_of(dialogs.begin(), dialogs.end(), [&](QObject *o) { return o->property("title").toString() == title && o->property("opened").toBool(); });
            };
            QTRY_VERIFY2(popup(), qPrintable(title));
            type(u"Escape"_s);
            QTRY_VERIFY(!popup());
        }
        QSignalSpy quit(&m_engine, &QQmlEngine::quit);
        type(u"Ctrl+Q"_s);
        QCOMPARE(quit.count(), 1);
        type(u"Ctrl+W"_s);
        QTRY_VERIFY(!m_window->isVisible());
        m_window->show();
    }

    // Nothing builds before every file is reviewed, an edit needs a new
    // review, and what's built is the reviewed text.
    void aurReview()
    {
        ONLY_IN_PART(3);
        if (m_store->sourceIndex(u"aur"_s) < 0) {
            QSKIP("Only on Arch Linux");
        }
        const auto click = [&](const QString &text) {
            QQuickItem *item = nullptr;
            QTRY_VERIFY2(item = findText(text), qPrintable(text));
            press(item);
            QTest::qWait(300);
        };
        const auto approvable = [&] {
            const auto *button = findText(u"Approve and Build"_s);
            return button && button->isEnabled();
        };
        m_transactions->perform(u"update"_s, {find(m_store->updates(), u"example-git"_s)});
        QTRY_VERIFY(findText(u"Mark This File Reviewed"_s));
        QTest::qWait(500);
        QVERIFY(!approvable());
        QVERIFY(findText(u"0 of 2 files reviewed"_s));
        QQuickItem *editor = nullptr;
        for (auto *item : m_window->findChildren<QQuickItem *>()) {
            const auto *accessible = item->isVisible() && item->inherits("QQuickTextArea") ? QAccessible::queryAccessibleInterface(item) : nullptr;
            editor = accessible && accessible->text(QAccessible::Name) == u"File contents"_s ? item : editor;
        }
        QVERIFY(editor);
        QVERIFY(editor->property("text").toString().startsWith("pkgname"_L1));
        editor->setProperty("text", editor->property("text").toString() + u"# edited in the review\n"_s);
        QTest::qWait(300);
        click(u"Mark This File Reviewed"_s);
        QVERIFY(!approvable());
        click(u"Mark This File Reviewed"_s);
        QVERIFY(approvable());

        QVERIFY(!editor->property("readOnly").toBool());
        // The dialog moved on to the second file.
        QVERIFY(editor->property("text").toString().startsWith("pkgbase"_L1));
        editor->setProperty("text", editor->property("text").toString() + u"\n"_s);
        QTest::qWait(300);
        QVERIFY(!approvable());
        click(u"Mark This File Reviewed"_s);
        QVERIFY(approvable());
        QCOMPARE(Environment::calls(u"makepkg"_s), QStringList());
        click(u"Approve and Build"_s);
        QTRY_COMPARE_WITH_TIMEOUT(m_transactions->phase(), Transactions::Finished, 15000);
        QVERIFY2(m_transactions->ok(), qPrintable(m_transactions->log()));
        QVERIFY2(m_transactions->log().contains("# edited in the review"_L1), qPrintable(m_transactions->log()));
        QCOMPARE(Environment::calls(u"makepkg"_s).size(), 1);
        const QStringList privileged = Environment::calls(u"pkexec"_s);
        QCOMPARE(privileged.size(), 1);
        QVERIFY(privileged.first().startsWith("pkexec --disable-internal-agent pacman -U --noconfirm -- "_L1));
        m_transactions->close();
        QTRY_COMPARE(m_store->updates()->find(u"example-git"_s), -1);
        QTRY_VERIFY(idle());
    }

    // Confirming, running and closing with the mouse.
    void transactionDialog()
    {
        ONLY_IN_PART(2);
        const auto click = [this](const QString &text) {
            QQuickItem *item = nullptr;
            QTRY_VERIFY2(item = findText(text), qPrintable(text));
            QTest::qWait(300);
            press(item);
        };
        const QVariantList vlc{find(m_store->installed(), u"vlc"_s)};
        m_transactions->perform(u"remove"_s, vlc);
        QTRY_COMPARE(m_transactions->phase(), Transactions::Confirming);
        click(u"Cancel"_s);
        QTRY_COMPARE(m_transactions->phase(), Transactions::Idle);
        QCOMPARE(Environment::calls(u"pkexec"_s), QStringList());
        m_transactions->perform(u"remove"_s, vlc);
        QTRY_COMPARE(m_transactions->phase(), Transactions::Confirming);
        // The packages, and the commands only when asked for.
        QTRY_VERIFY(findText(u"To remove"_s));
        click(u"Show Details"_s);
        QTRY_VERIFY(!findText(u"To remove"_s));
        click(u"Hide Details"_s);
        QTRY_VERIFY(findText(u"To remove"_s));
        click(m_transactions->verb());
        QTRY_COMPARE_WITH_TIMEOUT(m_transactions->phase(), Transactions::Finished, 10000);
        QVERIFY(m_transactions->ok());
        QCOMPARE(Environment::calls(u"pkexec"_s).size(), 1);
        click(u"Close"_s);
        QTRY_COMPARE(m_transactions->phase(), Transactions::Idle);
        QTRY_VERIFY(idle());
    }

    void opensDetails()
    {
        for (const QString &name : {u"mesa"_s, u"org.kde.krita"_s}) {
            QVERIFY(QMetaObject::invokeMethod(m_window, "push", Q_ARG(QString, u"DetailsPage"_s), Q_ARG(QVariant, QVariantMap({{u"record"_s, find(m_store->installed(), name)}}))));
            QTest::qWait(700);
        }
    }
};

int main(int argc, char *argv[])
{
    return runTest<PagesTest>(argc, argv);
}
#include "tst_pages.moc"
