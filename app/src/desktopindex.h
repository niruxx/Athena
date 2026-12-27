// Finding and opening installed applications by package name.
#pragma once

#include <QHash>
#include <QJSEngine>
#include <QObject>
#include <QQmlEngine>

class DesktopIndex : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // Goes up when the answers of canOpen() may have changed.
    Q_PROPERTY(int revision READ revision NOTIFY revisionChanged)

public:
    explicit DesktopIndex(QObject *parent = nullptr);

    int revision() const { return m_revision; }
    Q_INVOKABLE bool canOpen(const QString &package) const { return m_files.contains(package); }
    Q_INVOKABLE void open(const QString &package);

    // Desktop file paths by application ID and by executable name.
    static QHash<QString, QString> scan(const QStringList &folders);

Q_SIGNALS:
    void revisionChanged();

private:
    void refresh();

    QHash<QString, QString> m_files;
    int m_revision = 0;
};
