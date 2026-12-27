#include "background.h"

#include "bridge.h"
#include "settings.h"

#include <KLocalizedString>
#include <KNotification>
#include <KStatusNotifierItem>
#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QMenu>
#include <QRandomGenerator>

using namespace Qt::StringLiterals;

namespace
{
const QString Portal = u"org.freedesktop.portal.Desktop"_s;
const QString RequestInterface = u"org.freedesktop.portal.Request"_s;
}

Background::Background(QObject *parent)
    : QObject(parent)
{
    connect(&m_timer, &QTimer::timeout, this, &Background::check);
    connect(Settings::instance(), &Settings::changed, this, [this](const QString &name) {
        if (name == "backgroundUpdates"_L1) {
            if (Settings::instance()->flag(name)) {
                start();
            } else {
                const bool revoke = wanted();
                stop();
                if (revoke) {
                    // Also takes Athena out of the login startup.
                    ask(false);
                }
            }
        } else if (name == "updateCheckMinutes"_L1 && m_active) {
            m_timer.start(std::chrono::minutes(Settings::instance()->value(name).toInt()));
        }
    });
    if (Settings::instance()->flag(u"backgroundUpdates"_s)) {
        start();
    }
}

void Background::start()
{
    stop();
    ask(true);
}

void Background::stop()
{
    ++m_generation;
    m_timer.stop();
    if (!m_request.isEmpty()) {
        const auto bus = QDBusConnection::sessionBus();
        bus.send(QDBusMessage::createMethodCall(Portal, m_request, RequestInterface, u"Close"_s));
        QDBusConnection(bus).disconnect(Portal, m_request, RequestInterface, u"Response"_s, this, SLOT(response(uint, QVariantMap)));
        m_request.clear();
    }
    delete m_tray;
    m_tray = nullptr;
    if (m_notification) {
        m_notification->close();
    }
    m_known.clear();
    if (m_active) {
        m_active = false;
        Q_EMIT activeChanged();
    }
}

void Background::ask(bool autostart)
{
    auto bus = QDBusConnection::sessionBus();
    const QString token = u"athena_%1"_s.arg(QRandomGenerator::global()->generate());
    const QString path = u"/org/freedesktop/portal/desktop/request/%1/%2"_s.arg(bus.baseService().mid(1).replace(u'.', u'_'), token);
    if (autostart) {
        // Listen first: the answer can arrive before the call returns.
        m_request = path;
        bus.connect(Portal, path, RequestInterface, u"Response"_s, this, SLOT(response(uint, QVariantMap)));
    }
    const QString appImage = qEnvironmentVariable("APPIMAGE");
    auto call = QDBusMessage::createMethodCall(Portal, u"/org/freedesktop/portal/desktop"_s, u"org.freedesktop.portal.Background"_s, u"RequestBackground"_s);
    call << QString()
         << QVariantMap{
                {u"handle_token"_s, token},
                {u"reason"_s, i18n("Check for software updates and notify you while Athena is closed")},
                {u"autostart"_s, autostart},
                {u"commandline"_s, QStringList{appImage.isEmpty() ? QCoreApplication::applicationFilePath() : appImage, u"--background"_s}},
                {u"dbus-activatable"_s, false},
            };
    auto *watcher = new QDBusPendingCallWatcher(bus.asyncCall(call, 10000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, autostart, generation = m_generation] {
        watcher->deleteLater();
        const QDBusPendingReply<QDBusObjectPath> reply = *watcher;
        if (autostart && generation == m_generation && reply.isError()) {
            refuse(i18n("The desktop's Background portal is unavailable: %1", reply.error().message()));
        }
    });
}

void Background::response(uint code, const QVariantMap &results)
{
    QDBusConnection::sessionBus().disconnect(Portal, m_request, RequestInterface, u"Response"_s, this, SLOT(response(uint, QVariantMap)));
    m_request.clear();
    if (code != 0 || !results.value(u"background"_s).toBool()) {
        refuse(i18n("The desktop didn't allow Athena to run in the background."));
        return;
    }
    m_active = true;
    showTray();
    Q_EMIT activeChanged();
    m_timer.start(std::chrono::minutes(Settings::instance()->value(u"updateCheckMinutes"_s).toInt()));
    check();
}

void Background::refuse(const QString &reason)
{
    stop();
    Settings::instance()->set(u"backgroundUpdates"_s, false);
    Q_EMIT refused(reason);
}

void Background::showTray()
{
    m_tray = new KStatusNotifierItem(u"athena"_s, this);
    m_tray->setCategory(KStatusNotifierItem::SystemServices);
    m_tray->setStatus(KStatusNotifierItem::Active);
    m_tray->setIconByName(u"system-software-update"_s);
    m_tray->setTitle(u"Athena"_s);
    m_tray->setToolTip(u"system-software-update"_s, u"Athena"_s, i18n("Check and install software updates"));
    m_tray->setStandardActionsEnabled(false);
    auto *menu = new QMenu;
    menu->addAction(QIcon::fromTheme(u"io.github.niruxx.Athena"_s), i18n("Open Athena"), this, &Background::openRequested);
    menu->addAction(QIcon::fromTheme(u"system-software-update"_s), i18n("Update…"), this, &Background::updateRequested);
    menu->addAction(QIcon::fromTheme(u"application-exit"_s), i18n("Quit"), qApp, &QCoreApplication::quit);
    m_tray->setContextMenu(menu);
    connect(m_tray, &KStatusNotifierItem::activateRequested, this, &Background::openRequested);
}

void Background::check()
{
    if (!m_active || m_checking) {
        return;
    }
    m_checking = true;
    const auto *settings = Settings::instance();
    const QJsonObject args{{u"aur"_s, settings->flag(u"aurEnabled"_s)},
                           {u"flatpak"_s, settings->flag(u"flatpakEnabled"_s)},
                           {u"snap"_s, settings->flag(u"snapEnabled"_s)}};
    Bridge::call(u"update_names"_s, args, this, [this, generation = m_generation](const QJsonValue &value, const QString &) {
        m_checking = false;
        if (generation != m_generation || !m_active) {
            check();
            return;
        }
        const QStringList updates = value.toVariant().toStringList();
        // Only say something new.
        if (!updates.isEmpty() && updates != m_known) {
            notify(updates.size());
        } else if (updates.isEmpty() && m_notification) {
            m_notification->close();
        }
        m_known = updates;
    });
}

void Background::notify(int count)
{
    if (m_notification) {
        m_notification->close();
    }
    m_notification = new KNotification(u"updatesAvailable"_s, KNotification::Persistent, this);
    connect(m_notification, &QObject::destroyed, this, [this, notification = m_notification] {
        if (m_notification == notification) {
            m_notification = nullptr;
        }
    });
    m_notification->setComponentName(u"athena"_s);
    m_notification->setTitle(i18n("Software Updates Available"));
    m_notification->setText(i18np("%1 package has an update. Open Athena to review and install it.",
                                  "%1 packages have updates. Open Athena to review and install them.",
                                  count));
    m_notification->setIconName(u"system-software-update"_s);
    connect(m_notification->addDefaultAction(i18n("Review Updates")), &KNotificationAction::activated, this, &Background::updatesRequested);
    connect(m_notification->addAction(i18n("Review Updates")), &KNotificationAction::activated, this, &Background::updatesRequested);
    m_notification->sendEvent();
}
