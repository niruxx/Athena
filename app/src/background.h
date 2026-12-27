// Optional update checks while no window is open, with the desktop's
// permission: a notification, and an icon in the system tray.
#pragma once

#include <QDBusObjectPath>
#include <QObject>
#include <QStringList>
#include <QTimer>

class KNotification;
class KStatusNotifierItem;

class Background : public QObject
{
    Q_OBJECT

public:
    explicit Background(QObject *parent = nullptr);

    // Allowed to keep running without a window.
    bool active() const { return m_active; }
    // Allowed, or still waiting for the answer.
    bool wanted() const { return m_active || !m_request.isEmpty(); }
    void check();

Q_SIGNALS:
    void activeChanged();
    // The desktop said no, or can't be asked.
    void refused(const QString &reason);
    void openRequested();
    void updatesRequested();
    void updateRequested();

private Q_SLOTS:
    void response(uint code, const QVariantMap &results);

private:
    void start();
    void stop();
    void ask(bool autostart);
    void refuse(const QString &reason);
    void showTray();
    void notify(int count);

    bool m_active = false;
    bool m_checking = false;
    int m_generation = 0;
    QString m_request;
    QTimer m_timer;
    QStringList m_known;
    KStatusNotifierItem *m_tray = nullptr;
    KNotification *m_notification = nullptr;
};
