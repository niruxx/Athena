// Preferences, stored in athenarc.
#pragma once

#include <KSharedConfig>
#include <QJSEngine>
#include <QQmlEngine>
#include <QVariantHash>
#include <qqmlregistration.h>

// A property with its getter, setter and signal, kept in m_values.
#define PREFERENCE(Type, name)                                                                                                                                 \
    Q_PROPERTY(Type name READ name WRITE set_##name NOTIFY name##Changed)                                                                                      \
public:                                                                                                                                                        \
    Type name() const { return value(QStringLiteral(#name)).value<Type>(); }                                                                                   \
    void set_##name(const Type &next) { set(QStringLiteral(#name), next); }                                                                                    \
    Q_SIGNAL void name##Changed();

// One property per preference, such as `Settings.compactRows`. Writing a
// property from QML or with set() stores it.
class Settings : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    PREFERENCE(QString, colorScheme)
    PREFERENCE(QString, startPage)
    PREFERENCE(bool, closeOnSuccess)
    PREFERENCE(bool, skipConfirmations)
    PREFERENCE(bool, showArchitecture)
    PREFERENCE(bool, showSize)
    PREFERENCE(bool, compactRows)
    PREFERENCE(int, dnfMetadataHours)
    PREFERENCE(bool, hideGroups)
    PREFERENCE(bool, checkReleases)
    PREFERENCE(QString, logFolder)
    PREFERENCE(QString, logLevel)
    PREFERENCE(bool, setupComplete)
    PREFERENCE(QStringList, archNewsRead)
    PREFERENCE(bool, aurEnabled)
    PREFERENCE(bool, snapshotBeforeTransactions)
    PREFERENCE(bool, backgroundUpdates)
    PREFERENCE(int, updateCheckMinutes)
    PREFERENCE(bool, flatpakEnabled)
    PREFERENCE(bool, snapEnabled)
    PREFERENCE(bool, gridView)
    PREFERENCE(bool, sidebarCollapsed)
    PREFERENCE(int, sidebarWidth)

public:
    static Settings *instance();
    static Settings *create(QQmlEngine *, QJSEngine *);

    static QStringList names();
    QVariant value(const QString &name) const { return m_values.value(name); }
    bool flag(const QString &name) const { return value(name).toBool(); }
    QString text(const QString &name) const { return value(name).toString(); }
    Q_INVOKABLE void set(const QString &name, const QVariant &value);

    // Reads the values in `dconf dump` or `gsettings list-recursively` output,
    // by GSettings key. Public for tests.
    static QVariantMap parseGSettings(const QString &text);

Q_SIGNALS:
    void changed(const QString &name);

private:
    Settings();
    void importGSettings();
    void store(const QString &name, const QVariant &value);
    void applyColors();

    KSharedConfig::Ptr m_config;
    QVariantHash m_values;
};
