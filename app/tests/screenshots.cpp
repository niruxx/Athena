// athena_screenshots <folder> <width>x<height> <step>...
//
// Steps: page:<key>, push:<Type>[:json], dialog:<Type>[:json], details:<name>,
// search:<query>, set:<Preference>=<json>, click:<text>, wait:<ms>, back,
// check:<update>, <install|remove|update|reinstall>:<package>, confirm, and
// shot:<name>. The last few refuse to run without tests/fakebin.
#include "application.h"
#include "recordmodel.h"
#include "settings.h"
#include "store.h"
#include "transactions.h"

#include <QApplication>
#include <QElapsedTimer>
#include <QJsonDocument>
#include <QJsonObject>
#include <QQmlApplicationEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTest>

using namespace Qt::StringLiterals;

namespace
{
bool busy()
{
    auto *store = Store::instance();
    return !store->ready() || store->catalogLoading() || store->catalogStateLoading() || store->installedLoading() || store->updatesLoading() || store->searching()
        || store->newsLoading();
}

QQuickItem *findText(QQuickItem *item, const QString &text)
{
    if (!item->isVisible()) {
        return nullptr;
    }
    const auto children = item->childItems();
    for (QQuickItem *child : children) {
        if (auto *found = findText(child, text)) {
            return found;
        }
    }
    return item->property("text").toString() == text && item->width() > 0 ? item : nullptr;
}
}

int main(int argc, char *argv[])
{
    Application::prepare();
    QApplication app(argc, argv);
    Application::setUp();
    const QStringList arguments = app.arguments();
    const QString folder = arguments.value(1);
    const QSize size(arguments.value(2).section(u'x', 0, 0).toInt(), arguments.value(2).section(u'x', 1, 1).toInt());

    QQmlApplicationEngine engine;
    if (!Application::load(engine)) {
        return 1;
    }
    auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
    window->resize(size);
    window->show();
    const auto settle = [](int limit) {
        QElapsedTimer timer;
        timer.start();
        do {
            QTest::qWait(150);
        } while (busy() && timer.elapsed() < limit);
    };
    settle(30000);

    const auto properties = [](const QString &json) {
        return QVariant(QJsonDocument::fromJson(json.toUtf8()).object().toVariantMap());
    };
    for (const QString &step : arguments.mid(3)) {
        const QString kind = step.section(u':', 0, 0);
        const QString value = step.section(u':', 1);
        const QString type = value.section(u':', 0, 0);
        if (kind == "page"_L1) {
            Q_EMIT Store::instance()->pageRequested(value);
        } else if (kind == "push"_L1 || kind == "dialog"_L1) {
            QMetaObject::invokeMethod(window, kind == "push"_L1 ? "push" : "dialog", Q_ARG(QString, type), Q_ARG(QVariant, properties(value.section(u':', 1))));
        } else if (kind == "details"_L1) {
            for (const RecordModel *model : {Store::instance()->catalog(), Store::instance()->installed()}) {
                if (const int row = model->find(value); row >= 0) {
                    QVariantMap record = model->get(row);
                    if (const QVariantList offers = record.value(u"offers"_s).toList(); !offers.isEmpty()) {
                        QVariantMap offer = offers.constFirst().toMap();
                        offer.insert(u"title"_s, record.value(u"title"_s));
                        offer.insert(u"icon"_s, record.value(u"icon"_s));
                        record = offer;
                    }
                    QMetaObject::invokeMethod(window, "push", Q_ARG(QString, u"DetailsPage"_s), Q_ARG(QVariant, QVariantMap({{u"record"_s, record}})));
                    break;
                }
            }
        } else if (kind == "search"_L1) {
            Store::instance()->search(value, u"name"_s, -1);
            Q_EMIT Store::instance()->pageRequested(u"search"_s);
        } else if (kind == "set"_L1) {
            const auto json = QJsonDocument::fromJson("[" + value.section(u'=', 1).toUtf8() + "]");
            Settings::instance()->set(value.section(u'=', 0, 0), json[0].toVariant());
        } else if (kind == "click"_L1) {
            if (auto *item = findText(window->contentItem(), value)) {
                QTest::mouseClick(window, Qt::LeftButton, {}, item->mapToScene(QPointF(item->width() / 2, item->height() / 2)).toPoint());
            } else {
                qWarning("Nothing says \"%s\"", qPrintable(value));
            }
        } else if (kind == "check"_L1) {
            auto *updates = Store::instance()->updates();
            updates->setChecked(updates->get(updates->find(value)).value(u"key"_s).toString(), true);
        } else if (QStringList({u"install"_s, u"remove"_s, u"update"_s, u"reinstall"_s, u"confirm"_s}).contains(kind)) {
            if (qEnvironmentVariableIsEmpty("ATHENA_FAKE_STATE")) {
                qFatal("Transactions only run against the fake package managers");
            }
            if (kind == "confirm"_L1) {
                Transactions::instance()->confirm();
            } else {
                const RecordModel *model = kind == "install"_L1 ? Store::instance()->results() : kind == "update"_L1 ? Store::instance()->updates() : Store::instance()->installed();
                Transactions::instance()->perform(kind, {model->get(model->find(value))});
            }
        } else if (kind == "wait"_L1) {
            QTest::qWait(value.toInt());
        } else if (kind == "back"_L1) {
            QMetaObject::invokeMethod(window, "back");
        } else if (kind == "shot"_L1) {
            settle(20000);
            window->grabWindow().save(folder + u'/' + value + u".png"_s);
        }
        QTest::qWait(300);
    }
    return 0;
}
