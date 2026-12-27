#include "application.h"
#include "background.h"
#include "bridge.h"
#include "settings.h"
#include "store.h"
#include "transactions.h"

#include <KDBusService>
#include <KLocalizedString>
#include <KWindowSystem>
#include <QApplication>
#include <QCommandLineParser>
#include <QQmlApplicationEngine>
#include <QQuickWindow>

using namespace Qt::StringLiterals;

int main(int argc, char *argv[])
{
    // The runner for AUR builds the user reviewed. Needs no display.
    if (argc >= 2 && qstrcmp(argv[1], "--execute-reviewed-aur") == 0) {
        return Bridge::executeReviewedAur(QString::fromLocal8Bit(argc > 2 ? argv[2] : ""));
    }

    // Answering these needs no display either.
    for (int i = 1; i < argc; ++i) {
        const QByteArray argument(argv[i]);
        if (argument == "--version" || argument == "-v" || argument == "--help" || argument == "-h") {
            qputenv("QT_QPA_PLATFORM", "offscreen");
        }
    }

    Application::prepare();
    QApplication app(argc, argv);
    Application::setUp();

    QCommandLineParser parser;
    const QCommandLineOption background(u"background"_s, i18n("Start background update checks without opening a window"));
    const QCommandLineOption updates(u"updates"_s, i18n("Open the Updates page"));
    parser.addOptions({background, updates});
    parser.addHelpOption();
    parser.addVersionOption();
    parser.process(app);

    if (parser.isSet(background) && !Settings::instance()->flag(u"backgroundUpdates"_s)) {
        return 0;
    }
    // A second start hands its arguments to the first and exits.
    KDBusService service(KDBusService::Unique | KDBusService::NoExitOnFailure);

    Background checks;
    QQmlApplicationEngine engine;
    QQuickWindow *window = nullptr;

    const auto keepRunning = [&] {
        QApplication::setQuitOnLastWindowClosed(!checks.wanted());
    };
    const auto open = [&](const QString &page) {
        if (!window) {
            if (!Application::load(engine)) {
                QApplication::exit(1);
                return;
            }
            window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
        }
        window->show();
        KWindowSystem::updateStartupId(window);
        window->raise();
        KWindowSystem::activateWindow(window);
        if (!page.isEmpty()) {
            Q_EMIT Store::instance()->pageRequested(page);
        }
    };

    keepRunning();
    QObject::connect(&checks, &Background::activeChanged, &app, keepRunning);
    QObject::connect(&checks, &Background::openRequested, &app, [&] {
        open({});
    });
    QObject::connect(&checks, &Background::updatesRequested, &app, [&] {
        open(u"updates"_s);
    });
    QObject::connect(&checks, &Background::updateRequested, &app, [&] {
        open(u"update-all"_s);
    });
    QObject::connect(&checks, &Background::refused, &app, [&](const QString &reason) {
        keepRunning();
        if (window && window->isVisible()) {
            Q_EMIT Store::instance()->problem(i18n("Background Checks Unavailable"), reason);
        } else {
            qWarning("Background checks: %s", qPrintable(reason));
            QApplication::quit();
        }
    });
    QObject::connect(&service, &KDBusService::activateRequested, &app, [&](const QStringList &arguments) {
        if (arguments.contains("--updates"_L1)) {
            open(u"updates"_s);
        } else if (!arguments.contains("--background"_L1)) {
            open({});
        }
    });

    if (!parser.isSet(background)) {
        open(parser.isSet(updates) ? u"updates"_s : QString());
    }
    return QApplication::exec();
}
