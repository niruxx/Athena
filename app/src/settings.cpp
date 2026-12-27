#include "settings.h"

#include <KColorScheme>
#include <KConfigGroup>
#include <QApplication>
#include <QFile>
#include <QMetaProperty>
#include <QPalette>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>

using namespace Qt::StringLiterals;

namespace
{
struct Preference {
    QString name;
    // The GTK version's GSettings key, also used in athenarc.
    QString key;
    QVariant fallback;
};

const QList<Preference> &preferences()
{
    static const QList<Preference> list{
        {u"colorScheme"_s, u"color-scheme"_s, u"default"_s}, // default, light, dark, athena
        {u"startPage"_s, u"start-page"_s, u"home"_s},
        {u"closeOnSuccess"_s, u"close-on-success"_s, false},
        {u"skipConfirmations"_s, u"skip-confirmations"_s, false},
        {u"showArchitecture"_s, u"show-architecture"_s, false},
        {u"showSize"_s, u"show-size"_s, false},
        {u"compactRows"_s, u"compact-rows"_s, false},
        {u"dnfMetadataHours"_s, u"dnf-metadata-hours"_s, 24},
        {u"hideGroups"_s, u"hide-groups"_s, false},
        {u"checkReleases"_s, u"check-releases"_s, true},
        {u"logFolder"_s, u"log-folder"_s, QString()},
        {u"logLevel"_s, u"log-level"_s, u"info"_s}, // error, info, debug
        {u"setupComplete"_s, u"setup-complete"_s, false},
        {u"archNewsRead"_s, u"arch-news-read"_s, QStringList()},
        {u"aurEnabled"_s, u"aur-enabled"_s, true},
        {u"snapshotBeforeTransactions"_s, u"snapshot-before-transactions"_s, false},
        {u"backgroundUpdates"_s, u"background-updates"_s, false},
        {u"updateCheckMinutes"_s, u"update-check-minutes"_s, 240},
        {u"flatpakEnabled"_s, u"flatpak-enabled"_s, true},
        {u"snapEnabled"_s, u"snap-enabled"_s, true},
        // New in the Qt version.
        {u"gridView"_s, u"grid-view"_s, true},
        {u"sidebarCollapsed"_s, u"sidebar-collapsed"_s, false},
        {u"sidebarWidth"_s, u"sidebar-width"_s, 0},
    };
    return list;
}

const Preference *preference(const QString &name)
{
    for (const Preference &p : preferences()) {
        if (p.name == name) {
            return &p;
        }
    }
    return nullptr;
}

QString output(const QString &program, const QStringList &arguments)
{
    if (QStandardPaths::findExecutable(program).isEmpty()) {
        return {};
    }
    QProcess process;
    process.start(program, arguments);
    return process.waitForFinished(3000) && process.exitCode() == 0 ? QString::fromUtf8(process.readAllStandardOutput()) : QString();
}
}

Settings *Settings::instance()
{
    static Settings *settings = new Settings;
    return settings;
}

Settings *Settings::create(QQmlEngine *, QJSEngine *)
{
    QJSEngine::setObjectOwnership(instance(), QJSEngine::CppOwnership);
    return instance();
}

Settings::Settings()
    : m_config(KSharedConfig::openConfig(u"athenarc"_s))
{
    KConfigGroup group = m_config->group(u"General"_s);
    if (!group.readEntry("imported-gsettings", false)) {
        importGSettings();
        group.writeEntry("imported-gsettings", true);
        m_config->sync();
    }
    for (const Preference &p : preferences()) {
        m_values.insert(p.name, group.readEntry(p.key, p.fallback));
    }
    applyColors();
}

QStringList Settings::names()
{
    QStringList names;
    for (const Preference &p : preferences()) {
        names.append(p.name);
    }
    return names;
}

void Settings::set(const QString &name, const QVariant &input)
{
    const Preference *p = preference(name);
    QVariant next = input;
    if (!p || !next.convert(p->fallback.metaType())) {
        return;
    }
    if (name == "updateCheckMinutes"_L1) {
        next = std::clamp(next.toInt(), 15, 1440);
    }
    const auto property = metaObject()->property(metaObject()->indexOfProperty(name.toLatin1().constData()));
    if (next == value(name)) {
        // The control that sent something else shows this value again.
        if (next != input) {
            property.notifySignal().invoke(this);
        }
        return;
    }
    m_values.insert(name, next);
    store(name, next);
    property.notifySignal().invoke(this);
    // Once whoever changed it is done.
    QMetaObject::invokeMethod(
        this,
        [this, name] {
            if (name == "colorScheme"_L1) {
                applyColors();
            }
            Q_EMIT changed(name);
        },
        Qt::QueuedConnection);
}

void Settings::store(const QString &name, const QVariant &value)
{
    m_config->group(u"General"_s).writeEntry(preference(name)->key, value);
    m_config->sync();
}

QVariantMap Settings::parseGSettings(const QString &text)
{
    static const QRegularExpression line(u"^(?:io\\.github\\.niruxx\\.Athena\\s+)?([a-z-]+)(?:=|\\s+)(.+)$"_s);
    static const QRegularExpression quoted(u"'((?:[^'\\\\]|\\\\.)*)'|\"((?:[^\"\\\\]|\\\\.)*)\""_s);
    static const QRegularExpression escape(u"\\\\(.)"_s);
    QVariantMap values;
    for (const QString &raw : text.split(u'\n')) {
        const auto match = line.match(raw.trimmed());
        if (!match.hasMatch()) {
            continue;
        }
        const QString value = match.captured(2).trimmed();
        QStringList strings;
        for (auto it = quoted.globalMatch(value); it.hasNext();) {
            const auto part = it.next();
            strings.append((part.captured(1) + part.captured(2)).replace(escape, u"\\1"_s));
        }
        if (value.startsWith(u'[') || value.startsWith("@as"_L1)) {
            values.insert(match.captured(1), strings);
        } else if (value.startsWith(u'\'') || value.startsWith(u'"')) {
            values.insert(match.captured(1), strings.value(0));
        } else if (value == "true"_L1 || value == "false"_L1) {
            values.insert(match.captured(1), value == "true"_L1);
        } else {
            bool ok = false;
            if (const int number = value.section(u' ', -1).toInt(&ok); ok) {
                values.insert(match.captured(1), number);
            }
        }
    }
    return values;
}

// The GTK version kept its preferences in GSettings. They're copied once and
// left where they are, so going back to it loses nothing.
void Settings::importGSettings()
{
    QString text = output(u"dconf"_s, {u"dump"_s, u"/io/github/niruxx/Athena/"_s});
    if (text.isEmpty()) {
        text = output(u"gsettings"_s, {u"list-recursively"_s, u"io.github.niruxx.Athena"_s});
    }
    const QVariantMap values = parseGSettings(text);
    KConfigGroup group = m_config->group(u"General"_s);
    for (const Preference &p : preferences()) {
        QVariant value = values.value(p.key);
        if (value.isValid() && value.convert(p.fallback.metaType()) && !group.hasKey(p.key)) {
            group.writeEntry(p.key, value);
        }
    }
}

void Settings::applyColors()
{
    const QString scheme = text(u"colorScheme"_s);
    QString path;
    if (scheme == "athena"_L1) {
        path = u":/athena/Athena.colors"_s;
    } else if (scheme == "light"_L1 || scheme == "dark"_L1) {
        const QString file = scheme == "light"_L1 ? u"BreezeLight.colors"_s : u"BreezeDark.colors"_s;
        path = QStandardPaths::locate(QStandardPaths::GenericDataLocation, u"color-schemes/"_s + file);
        if (path.isEmpty()) {
            path = u":/org.kde.kcolorscheme/color-schemes/"_s + file;
        }
        if (!QFile::exists(path)) {
            path = scheme == "dark"_L1 ? u":/athena/Athena.colors"_s : QString();
        }
    }
    if (path.isEmpty()) {
        if (qApp->property("KDE_COLOR_SCHEME_PATH").isValid()) {
            qApp->setProperty("KDE_COLOR_SCHEME_PATH", QVariant());
            qApp->setPalette(QPalette());
        }
        return;
    }
    // Read by KColorScheme, and so by Kirigami and the desktop style.
    qApp->setProperty("KDE_COLOR_SCHEME_PATH", path);
    qApp->setPalette(KColorScheme::createApplicationPalette(KSharedConfig::openConfig(path)));
}
