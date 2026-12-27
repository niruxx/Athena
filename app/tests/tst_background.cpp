// Background checks against a fake desktop: portal, tray and notifications.
// ctest runs this on a bus of its own; never run it on a real session's.
#include "background.h"
#include "environment.h"
#include "settings.h"

#include <QApplication>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDBusVirtualObject>
#include <QSignalSpy>
#include <QTest>

using namespace Qt::StringLiterals;

class Desktop : public QDBusVirtualObject
{
public:
    enum Answer { Allow, Deny, Silence };
    Answer answer = Allow;
    QList<QVariantMap> requests;
    QStringList closed, trayItems, notifications;

    QString introspect(const QString &) const override { return {}; }
    bool handleMessage(const QDBusMessage &message, const QDBusConnection &connection) override
    {
        const QString member = message.member();
        auto bus = connection;
        if (member == "RequestBackground"_L1) {
            const QVariantMap options = qdbus_cast<QVariantMap>(message.arguments().at(1));
            requests.append(options);
            const QString path = u"/org/freedesktop/portal/desktop/request/%1/%2"_s.arg(message.service().mid(1).replace(u'.', u'_'), options.value(u"handle_token"_s).toString());
            bus.send(message.createReply(QVariant::fromValue(QDBusObjectPath(path))));
            if (answer != Silence && options.value(u"autostart"_s).toBool()) {
                auto response = QDBusMessage::createSignal(path, u"org.freedesktop.portal.Request"_s, u"Response"_s);
                response << uint(answer) << QVariantMap{{u"background"_s, answer == Allow}, {u"autostart"_s, answer == Allow}};
                bus.send(response);
            }
        } else if (member == "Close"_L1) {
            closed.append(message.path());
            bus.send(message.createReply());
        } else if (member == "RegisterStatusNotifierItem"_L1) {
            trayItems.append(message.arguments().at(0).toString());
            bus.send(message.createReply());
        } else if (member == "GetCapabilities"_L1) {
            bus.send(message.createReply(QStringList{u"actions"_s, u"body"_s}));
        } else if (member == "GetServerInformation"_L1) {
            bus.send(message.createReply(QVariantList{u"Fake"_s, u"Athena"_s, u"1"_s, u"1.2"_s}));
        } else if (member == "Notify"_L1) {
            // Older frameworks send a notification again, replacing itself.
            const uint replaces = message.arguments().at(1).toUInt();
            if (replaces == 0) {
                notifications.append(message.arguments().at(4).toString());
            }
            bus.send(message.createReply(replaces ? replaces : uint(notifications.size())));
        } else if (member == "CloseNotification"_L1) {
            bus.send(message.createReply());
        } else if (message.interface() == "org.freedesktop.DBus.Properties"_L1 && member == "Get"_L1) {
            const bool host = message.arguments().at(1) == u"IsStatusNotifierHostRegistered"_s;
            bus.send(message.createReply(QVariant::fromValue(QDBusVariant(host ? QVariant(true) : QVariant(0)))));
        } else {
            return false;
        }
        return true;
    }
};

class BackgroundTest : public QObject
{
    Q_OBJECT

    Desktop m_desktop;
    Settings *m_settings = Settings::instance();

    void enable(bool on)
    {
        m_settings->set(u"backgroundUpdates"_s, on);
        QTest::qWait(0);
    }

private Q_SLOTS:
    void initTestCase()
    {
        // As the desktop: another connection to the same bus.
        auto bus = QDBusConnection::connectToBus(QDBusConnection::SessionBus, u"desktop"_s);
        QVERIFY(bus.isConnected());
        QVERIFY(bus.registerVirtualObject(u"/"_s, &m_desktop, QDBusConnection::SubPath));
        for (const char *name : {"org.freedesktop.portal.Desktop", "org.kde.StatusNotifierWatcher", "org.freedesktop.Notifications"}) {
            QVERIFY2(bus.registerService(QString::fromLatin1(name)), "This is a real session's bus");
        }
        const QString folder = qEnvironmentVariable("XDG_DATA_HOME") + u"/knotifications6"_s;
        QVERIFY(QDir().mkpath(folder));
        QVERIFY(QFile::copy(QStringLiteral(NOTIFYRC), folder + u"/athena.notifyrc"_s));
    }
    void init()
    {
        m_desktop.requests.clear();
        m_desktop.closed.clear();
        m_desktop.trayItems.clear();
        m_desktop.notifications.clear();
    }
    void cleanup() { enable(false); }

    void allowed()
    {
        m_desktop.answer = Desktop::Allow;
        Background background;
        QVERIFY(!background.wanted());
        enable(true);
        QTRY_VERIFY(background.active());
        QCOMPARE(m_desktop.requests.size(), 1);
        QCOMPARE(m_desktop.requests.first().value(u"autostart"_s), true);
        QCOMPARE(qdbus_cast<QStringList>(m_desktop.requests.first().value(u"commandline"_s)).value(1), u"--background"_s);
        QTRY_COMPARE(m_desktop.trayItems.size(), 1);
        // Pending updates are announced once, not at every check.
        QTRY_COMPARE_WITH_TIMEOUT(m_desktop.notifications.size(), 1, 10000);
        QVERIFY(!m_desktop.notifications.first().isEmpty());
        background.check();
        QTest::qWait(1500);
        QCOMPARE(m_desktop.notifications.size(), 1);
        QCOMPARE(Environment::calls(u"pkexec"_s), QStringList());
        // Turning it off also takes back the login startup.
        enable(false);
        QTRY_COMPARE(m_desktop.requests.size(), 2);
        QCOMPARE(m_desktop.requests.last().value(u"autostart"_s), false);
        QVERIFY(!background.wanted());
    }

    void denied()
    {
        m_desktop.answer = Desktop::Deny;
        Background background;
        QSignalSpy refused(&background, &Background::refused);
        enable(true);
        QTRY_COMPARE(refused.count(), 1);
        QVERIFY(!background.wanted());
        QVERIFY(!m_settings->flag(u"backgroundUpdates"_s));
        QCOMPARE(m_desktop.trayItems, QStringList());
    }

    void cancelledWhileAsking()
    {
        m_desktop.answer = Desktop::Silence;
        Background background;
        enable(true);
        QTRY_COMPARE(m_desktop.requests.size(), 1);
        QVERIFY(background.wanted());
        QVERIFY(!background.active());
        enable(false);
        QTRY_COMPARE(m_desktop.closed.size(), 1);
        QVERIFY(m_desktop.closed.first().endsWith(m_desktop.requests.first().value(u"handle_token"_s).toString()));
        QVERIFY(!background.wanted());
    }
};

int main(int argc, char *argv[])
{
    Environment environment;
    QApplication app(argc, argv);
    BackgroundTest test;
    return QTest::qExec(&test, argc, argv);
}
#include "tst_background.moc"
