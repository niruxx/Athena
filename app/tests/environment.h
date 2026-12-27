// A throwaway home folder, and fake package managers instead of real ones.
#pragma once

#include <QDir>
#include <QFile>
#include <QStandardPaths>
#include <QTemporaryDir>

class Environment
{
public:
    // Before QApplication and anything that runs a command.
    Environment()
    {
        for (const char *name : {"HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_STATE_HOME", "ATHENA_FAKE_STATE"}) {
            const QString path = m_folder.filePath(QString::fromLatin1(name));
            QDir().mkpath(path);
            qputenv(name, path.toUtf8());
        }
        for (const char *name : {"APPDIR", "ATHENA_HOST_XDG_DATA_DIRS"}) {
            qunsetenv(name);
        }
        // Nothing but the fakes, and the interpreter they need: not even a
        // real apt or dnf can be found.
        const QString tools = m_folder.filePath(QStringLiteral("tools"));
        QDir().mkpath(tools);
        QFile::link(QStandardPaths::findExecutable(QStringLiteral("python3")), tools + QStringLiteral("/python3"));
        // The AUR build runs its tools through it.
        QFile::link(QStandardPaths::findExecutable(QStringLiteral("env")), tools + QStringLiteral("/env"));
        qputenv("PATH", QByteArray(FAKE_BIN) + ":" + tools.toUtf8());
        if (qEnvironmentVariableIsEmpty("QT_QPA_PLATFORM")) {
            qputenv("QT_QPA_PLATFORM", "offscreen");
        }
        // Not the user's own preferences.
        write(qEnvironmentVariable("XDG_CONFIG_HOME") + QStringLiteral("/athenarc"),
              "[General]\nimported-gsettings=true\nsetup-complete=true\ncheck-releases=false\ncolor-scheme=athena\n");
        // A mistake here could reach the real pacman.
        if (QFileInfo(QStandardPaths::findExecutable(QStringLiteral("pkexec"))).absolutePath() != QString::fromUtf8(FAKE_BIN)) {
            qFatal("The fake package managers aren't first in PATH");
        }
    }

    static QString state(const char *name) { return qEnvironmentVariable("ATHENA_FAKE_STATE") + u'/' + QString::fromLatin1(name); }
    static void write(const QString &path, const QByteArray &text)
    {
        QFile file(path);
        if (!file.open(QIODevice::WriteOnly) || file.write(text) != text.size()) {
            qFatal("Couldn't write %s", qPrintable(path));
        }
    }
    static QStringList calls(const QString &containing)
    {
        QFile file(state("calls.log"));
        return file.open(QIODevice::ReadOnly) ? QString::fromUtf8(file.readAll()).split(u'\n').filter(containing) : QStringList();
    }

private:
    QTemporaryDir m_folder;
};
