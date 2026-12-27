// The whole application, running against fake package managers.
#pragma once

#include "application.h"
#include "bridge.h"
#include "environment.h"
#include "recordmodel.h"
#include "settings.h"
#include "store.h"
#include "transactions.h"

#include <QAccessible>
#include <QApplication>
#include <QQmlApplicationEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QSignalSpy>
#include <QTest>

using namespace Qt::StringLiterals;

class ApplicationTest : public QObject
{
    Q_OBJECT

protected:
    QQmlApplicationEngine m_engine;
    QQuickWindow *m_window = nullptr;
    Store *m_store = Store::instance();
    Transactions *m_transactions = Transactions::instance();

    bool idle() const
    {
        return m_store->ready() && !m_store->catalogLoading() && !m_store->catalogStateLoading() && !m_store->installedLoading() && !m_store->updatesLoading() && !m_store->newsLoading();
    }
    static QVariantMap find(const RecordModel *model, const QString &name) { return model->get(model->find(name)); }

    // The topmost visible item showing `text`.
    static QQuickItem *findText(QQuickItem *item, const QString &text)
    {
        const auto children = item->isVisible() ? item->childItems() : QList<QQuickItem *>();
        for (auto child = children.crbegin(); child != children.crend(); ++child) {
            if (auto *found = findText(*child, text)) {
                return found;
            }
        }
        return item->isVisible() && item->property("text").toString() == text && item->width() > 0 ? item : nullptr;
    }
    QQuickItem *findText(const QString &text) const
    {
        return findText(m_window->contentItem()->parentItem() ? m_window->contentItem()->parentItem() : m_window->contentItem(), text);
    }
    // Whether a page is still sliding in or out. Clicks don't count until then.
    static bool moving(const QQuickItem *item)
    {
        if (item->inherits("QQuickStackView") && item->property("busy").toBool()) {
            return true;
        }
        const auto children = item->childItems();
        return std::any_of(children.cbegin(), children.cend(), moving);
    }
    void press(QQuickItem *item, Qt::MouseButton button = Qt::LeftButton)
    {
        QTRY_VERIFY(!moving(m_window->contentItem()));
        QTest::mouseClick(m_window, button, {}, item->mapToScene(QPointF(item->width() / 2, item->height() / 2)).toPoint());
    }

private Q_SLOTS:
    void initTestCase()
    {
        QTest::failOnWarning(QRegularExpression(u"niruxx/athena/(?!.*Image unavailable)"_s));
        QVERIFY(Application::load(m_engine));
        m_window = qobject_cast<QQuickWindow *>(m_engine.rootObjects().constFirst());
        m_window->resize(1366, 900);
        m_window->show();
        QTRY_VERIFY_WITH_TIMEOUT(idle(), 30000);
    }
};

template<typename Test>
int runTest(int argc, char *argv[], void (*before)() = nullptr)
{
    // As in main(): Athena starts itself to build reviewed AUR packages.
    if (argc >= 3 && qstrcmp(argv[1], "--execute-reviewed-aur") == 0) {
        return Bridge::executeReviewedAur(QString::fromLocal8Bit(argv[2]));
    }
    Environment environment;
    if (before) {
        before();
    }
    Application::prepare();
    QApplication app(argc, argv);
    Application::setUp();
    // As with a screen reader running: controls only name themselves for one.
    QAccessible::setActive(true);
    Test test;
    return QTest::qExec(&test, argc, argv);
}
