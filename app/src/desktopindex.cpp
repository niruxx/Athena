#include "desktopindex.h"

#include "store.h"

#include <KConfigGroup>
#include <KDesktopFile>
#include <KIO/ApplicationLauncherJob>
#include <KService>
#include <QDir>
#include <QDirIterator>
#include <QPointer>
#include <QProcess>
#include <QStandardPaths>
#include <QThreadPool>

using namespace Qt::StringLiterals;

DesktopIndex::DesktopIndex(QObject *parent)
    : QObject(parent)
{
    connect(Store::instance(), &Store::packagesChanged, this, &DesktopIndex::refresh);
    refresh();
}

// Not KSycoca: outside Plasma there's often no menu definition, and then it
// lists no applications.
QHash<QString, QString> DesktopIndex::scan(const QStringList &folders)
{
    static const QStringList wrappers{u"flatpak"_s, u"snap"_s, u"env"_s, u"sh"_s, u"bash"_s, u"xdg-open"_s, u"gtk-launch"_s, u"kioclient"_s};
    QHash<QString, QString> files, executables;
    for (const QString &folder : folders) {
        QDirIterator it(folder, {u"*.desktop"_s}, QDir::Files, QDirIterator::Subdirectories | QDirIterator::FollowSymlinks);
        while (it.hasNext()) {
            const QString path = it.next();
            const KDesktopFile file(path);
            const KConfigGroup group = file.desktopGroup();
            if (!file.hasApplicationType() || file.noDisplay() || group.readEntry("Hidden", false)) {
                continue;
            }
            const QString id = QDir(folder).relativeFilePath(path).replace(u'/', u'-').chopped(8);
            if (!files.contains(id)) {
                files.insert(id, path);
            }
            const QString program = QProcess::splitCommand(group.readEntry("Exec")).value(0).section(u'/', -1);
            if (!program.isEmpty() && !wrappers.contains(program) && !executables.contains(program)) {
                executables.insert(program, path);
            }
        }
    }
    for (auto it = executables.cbegin(); it != executables.cend(); ++it) {
        if (!files.contains(it.key())) {
            files.insert(it.key(), it.value());
        }
    }
    return files;
}

void DesktopIndex::refresh()
{
    QThreadPool::globalInstance()->start([guard = QPointer(this)] {
        const auto files = scan(QStandardPaths::standardLocations(QStandardPaths::ApplicationsLocation));
        QMetaObject::invokeMethod(qApp, [guard, files] {
            if (guard) {
                guard->m_files = files;
                ++guard->m_revision;
                Q_EMIT guard->revisionChanged();
                const auto names = files.keys();
                Store::instance()->setDesktopNames({names.cbegin(), names.cend()});
            }
        });
    });
}

void DesktopIndex::open(const QString &package)
{
    const QString path = m_files.value(package);
    if (path.isEmpty()) {
        return;
    }
    auto *job = new KIO::ApplicationLauncherJob(KService::Ptr(new KService(path)));
    connect(job, &KJob::result, this, [job] {
        if (job->error()) {
            Q_EMIT Store::instance()->toast(job->errorString());
        }
    });
    job->start();
}
