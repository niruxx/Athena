#include "application.h"

#include "imageprovider.h"
#include "settings.h"

#include <KAboutData>
#include <KIconTheme>
#include <KLocalizedQmlContext>
#include <KLocalizedString>
#include <QApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#ifdef HAVE_BREEZE_ICONS
#include <BreezeIcons>
#endif

using namespace Qt::StringLiterals;

void Application::prepare()
{
    KIconTheme::initTheme();
}

void Application::setUp()
{
#ifdef HAVE_BREEZE_ICONS
    BreezeIcons::initIcons();
#endif
    QIcon::setFallbackThemeName(u"breeze"_s);
    KLocalizedString::setApplicationDomain("athena");
    KAboutData about(u"athena"_s,
                     u"Athena"_s,
                     QStringLiteral(ATHENA_VERSION),
                     i18n("Every package manager on your system, in one place"),
                     KAboutLicense::GPL_V3,
                     QString(),
                     QString(),
                     u"https://github.com/niruxx/Athena"_s,
                     u"https://github.com/niruxx/Athena/issues"_s);
    about.setOrganizationDomain("niruxx.github.io");
    about.setDesktopFileName(u"io.github.niruxx.Athena"_s);
    KAboutData::setApplicationData(about);
    QApplication::setWindowIcon(QIcon::fromTheme(u"io.github.niruxx.Athena"_s, QIcon(u":/athena/io.github.niruxx.Athena.svg"_s)));
    // Native controls everywhere, unless the user chose another style.
    if (qEnvironmentVariableIsEmpty("QT_QUICK_CONTROLS_STYLE")) {
        QQuickStyle::setStyle(u"org.kde.desktop"_s);
    }
    Settings::instance();
}

bool Application::load(QQmlApplicationEngine &engine)
{
    engine.addImageProvider(u"athena"_s, new ImageProvider);
    KLocalization::setupLocalizedContext(&engine);
    engine.loadFromModule("io.github.niruxx.athena", "Main");
    return !engine.rootObjects().isEmpty();
}
