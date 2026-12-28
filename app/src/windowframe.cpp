#include "windowframe.h"

#include <KConfigGroup>
#include <KSharedConfig>
#include <QProcess>
#include <QStandardPaths>

using namespace Qt::StringLiterals;

QStringList WindowFrame::fromKWin(const QString &letters)
{
    QStringList names;
    for (const QChar letter : letters) {
        if (letter == u'I') {
            names.append(u"minimize"_s);
        } else if (letter == u'A') {
            names.append(u"maximize"_s);
        } else if (letter == u'X') {
            names.append(u"close"_s);
        }
    }
    return names;
}

QStringList WindowFrame::fromGnome(const QString &side)
{
    QStringList names = side.split(u',', Qt::SkipEmptyParts);
    names.removeIf([](const QString &name) {
        return name != "minimize"_L1 && name != "maximize"_L1 && name != "close"_L1;
    });
    return names;
}

WindowFrame::WindowFrame(QObject *parent)
    : QObject(parent)
{
    const QStringList desktops = qEnvironmentVariable("XDG_CURRENT_DESKTOP").toLower().split(u':');
    const auto runs = [&](std::initializer_list<QLatin1StringView> names) {
        return std::any_of(names.begin(), names.end(), [&](QLatin1StringView name) {
            return desktops.contains(name);
        });
    };
    m_square = runs({"niri"_L1, "hyprland"_L1, "sway"_L1});
    if (runs({"kde"_L1})) {
        const KConfigGroup group = KSharedConfig::openConfig(u"kwinrc"_s)->group(u"org.kde.kdecoration2"_s);
        m_left = fromKWin(group.readEntry("ButtonsOnLeft", u"MS"_s));
        m_right = fromKWin(group.readEntry("ButtonsOnRight", u"HIAX"_s));
    } else if (m_square) {
        // They ignore minimizing and maximizing.
        m_right = {u"close"_s};
    } else {
        m_right = {u"minimize"_s, u"maximize"_s, u"close"_s};
        if (runs({"gnome"_L1, "budgie"_L1, "x-cinnamon"_L1}) && !QStandardPaths::findExecutable(u"gsettings"_s).isEmpty()) {
            QProcess process;
            process.start(u"gsettings"_s, {u"get"_s, runs({"x-cinnamon"_L1}) ? u"org.cinnamon.desktop.wm.preferences"_s : u"org.gnome.desktop.wm.preferences"_s, u"button-layout"_s});
            if (process.waitForFinished(1000) && process.exitCode() == 0) {
                const QString layout = QString::fromUtf8(process.readAllStandardOutput()).trimmed().remove(u'\'');
                m_left = fromGnome(layout.section(u':', 0, 0));
                m_right = fromGnome(layout.section(u':', 1, 1));
            }
        }
    }
    // There's always a way out.
    if (!m_left.contains("close"_L1) && !m_right.contains("close"_L1)) {
        m_right.append(u"close"_s);
    }
}
