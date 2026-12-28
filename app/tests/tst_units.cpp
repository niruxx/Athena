// The parts that need neither a window nor package managers.
#include "desktopindex.h"
#include "environment.h"
#include "recordmodel.h"
#include "settings.h"
#include "windowframe.h"

#include <KConfigGroup>
#include <QElapsedTimer>
#include <QSignalSpy>
#include <QTest>

using namespace Qt::StringLiterals;

class Units : public QObject
{
    Q_OBJECT

    static QVariantMap record(const QString &source, const QString &name, double bytes, bool installed = true)
    {
        return {{u"key"_s, source + u'|' + name}, {u"source"_s, source == "pacman"_L1 ? 0 : 1}, {u"sourceKey"_s, source}, {u"name"_s, name}, {u"title"_s, name},
                {u"downloadBytes"_s, bytes}, {u"installed"_s, installed}, {u"isApp"_s, name != "linux"_L1}, {u"repository"_s, u"extra"_s}};
    }
    static QStringList names(const RecordFilter &filter)
    {
        QStringList names;
        for (int row = 0; row < filter.count(); ++row) {
            names.append(filter.get(row).value(u"name"_s).toString());
        }
        return names;
    }

private Q_SLOTS:
    void readsWindowButtons()
    {
        QCOMPARE(WindowFrame::fromKWin(u"HIAX"_s), QStringList({u"minimize"_s, u"maximize"_s, u"close"_s}));
        QCOMPARE(WindowFrame::fromKWin(u"XIA"_s), QStringList({u"close"_s, u"minimize"_s, u"maximize"_s}));
        QCOMPARE(WindowFrame::fromKWin(u"MS"_s), QStringList());
        QCOMPARE(WindowFrame::fromGnome(u"icon,appmenu"_s), QStringList());
        QCOMPARE(WindowFrame::fromGnome(u"minimize,maximize,close"_s), QStringList({u"minimize"_s, u"maximize"_s, u"close"_s}));
        const WindowFrame frame;
        QVERIFY(frame.property("left").toStringList().contains(u"close"_s) || frame.property("right").toStringList().contains(u"close"_s));
    }
    void readsGtkSettings()
    {
        const auto dump = Settings::parseGSettings(u"[/]\nstart-page='updates'\ncompact-rows=true\nupdate-check-minutes=uint32 60\narch-news-read=['a', 'it\\'s']\n"_s);
        QCOMPARE(dump.value(u"start-page"_s), u"updates"_s);
        QCOMPARE(dump.value(u"compact-rows"_s), true);
        QCOMPARE(dump.value(u"update-check-minutes"_s), 60);
        QCOMPARE(dump.value(u"arch-news-read"_s).toStringList(), QStringList({u"a"_s, u"it's"_s}));
        const auto list = Settings::parseGSettings(u"io.github.niruxx.Athena start-page 'search'\nio.github.niruxx.Athena arch-news-read @as []\n"_s);
        QCOMPARE(list.value(u"start-page"_s), u"search"_s);
        QCOMPARE(list.value(u"arch-news-read"_s).toStringList(), QStringList());
    }

    void storesSettings()
    {
        auto *settings = Settings::instance();
        QCOMPARE(settings->text(u"startPage"_s), u"home"_s);
        QSignalSpy changed(settings, &Settings::changed);
        settings->set(u"updateCheckMinutes"_s, 1);
        QCOMPARE(settings->value(u"updateCheckMinutes"_s), 15);
        settings->set(u"compactRows"_s, true);
        settings->set(u"nonsense"_s, true);
        QVERIFY(!settings->value(u"nonsense"_s).isValid());
        // QML reaches every preference through a property of its name.
        const auto *type = settings->metaObject();
        QCOMPARE(type->propertyCount() - type->propertyOffset(), Settings::names().size());
        for (const QString &name : Settings::names()) {
            QCOMPARE(settings->property(name.toLatin1().constData()), settings->value(name));
        }
        QTRY_COMPARE(changed.count(), 2);
        KConfig stored(qEnvironmentVariable("XDG_CONFIG_HOME") + u"/athenarc"_s, KConfig::SimpleConfig);
        QCOMPARE(stored.group(u"General"_s).readEntry("compact-rows", false), true);
    }

    void checksPacmanPackagesTogether()
    {
        RecordModel model;
        model.setLinkedSources({u"pacman"_s});
        model.setRecords({record(u"pacman"_s, u"linux"_s, 100), record(u"pacman"_s, u"mesa"_s, 50), record(u"flatpak"_s, u"krita"_s, 7), record(u"flatpak"_s, u"obs"_s, 8)});
        model.setChecked(u"flatpak|krita"_s, true);
        QCOMPARE(model.checkedCount(), 1);
        model.setChecked(u"pacman|mesa"_s, true);
        QCOMPARE(model.checkedCount(), 3);
        QCOMPARE(model.checkedBytes(), 157.0);
        model.setChecked(u"pacman|linux"_s, false);
        QCOMPARE(model.checkedCount(), 1);
        // What's gone after a reload isn't still selected.
        model.setRecords({record(u"flatpak"_s, u"obs"_s, 8)});
        QCOMPARE(model.checkedCount(), 0);
    }

    void filtersAndSorts()
    {
        RecordModel model;
        model.setRecords({record(u"pacman"_s, u"linux"_s, 100), record(u"flatpak"_s, u"krita"_s, 7, false), record(u"pacman"_s, u"mesa"_s, 50)});
        RecordFilter filter;
        filter.setSourceModel(&model);
        filter.setSortKey(u"downloadBytes"_s);
        QCOMPARE(names(filter), QStringList({u"krita"_s, u"mesa"_s, u"linux"_s}));
        filter.sortBy(u"downloadBytes"_s);
        QCOMPARE(names(filter), QStringList({u"linux"_s, u"mesa"_s, u"krita"_s}));
        filter.setKind(u"system"_s);
        QCOMPARE(names(filter), QStringList({u"linux"_s, u"mesa"_s}));
        filter.setAppsOnly(true);
        QCOMPARE(names(filter), QStringList({u"mesa"_s}));
        QCOMPARE(filter.hiddenByAppsOnly(), 1);
        filter.setAppsOnly(false);
        filter.setKind({});
        filter.setState(u"available"_s);
        QCOMPARE(names(filter), QStringList({u"krita"_s}));
        filter.setState({});
        filter.setText(u"MES"_s);
        filter.checkAll(true);
        QCOMPARE(model.checkedCount(), 1);
        QVERIFY(filter.allChecked());
    }

    void sortsLargeListsQuickly()
    {
        QList<QVariantMap> records;
        for (int i = 0; i < 20000; ++i) {
            records.append(record(u"pacman"_s, u"package-%1"_s.arg((i * 7919) % 20000), i));
        }
        RecordModel model;
        model.setRecords(records);
        RecordFilter filter;
        filter.setSortKey(u"title"_s);
        filter.setSourceModel(&model);
        QElapsedTimer timer;
        timer.start();
        filter.setText(u"package-19"_s);
        filter.setText({});
        qInfo("Filtering 20,000 records twice took %lld ms", timer.elapsed());
        QCOMPARE(filter.count(), 20000);
        QVERIFY(timer.elapsed() < 3000);
    }

    void findsDesktopFiles()
    {
        QTemporaryDir folder;
        Environment::write(folder.filePath(u"org.example.App.desktop"_s), "[Desktop Entry]\nType=Application\nName=Example\nExec=/usr/bin/example %U\n");
        Environment::write(folder.filePath(u"hidden.desktop"_s), "[Desktop Entry]\nType=Application\nName=Hidden\nExec=hidden\nNoDisplay=true\n");
        const auto found = DesktopIndex::scan({folder.path()});
        QVERIFY(found.contains(u"org.example.App"_s));
        QVERIFY(found.contains(u"example"_s));
        QVERIFY(!found.contains(u"hidden"_s));
    }
};

int main(int argc, char *argv[])
{
    Environment environment;
    QApplication app(argc, argv);
    Units test;
    return QTest::qExec(&test, argc, argv);
}
#include "tst_units.moc"
