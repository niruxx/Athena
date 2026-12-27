#include "bridge.h"

#include <QCoreApplication>
#include <QJsonDocument>
#include <QPointer>
#include <QThread>
#include <QThreadPool>

extern "C" {
char *athena_call(const char *method, const char *args);
void athena_free(char *text);
void athena_run(const char *args, void (*listener)(void *, const char *), void *user);
void athena_stop_after_step();
int athena_execute_reviewed_aur(const char *path);
}

namespace
{
// Requests mostly wait for package tools, so there can be more of them than
// processors. Never deleted: at exit, a slow mirror mustn't hold up quitting.
QThreadPool *pool()
{
    static QThreadPool *pool = [] {
        auto *pool = new QThreadPool;
        pool->setMaxThreadCount(12);
        return pool;
    }();
    return pool;
}

QByteArray json(const QJsonObject &object)
{
    return QJsonDocument(object).toJson(QJsonDocument::Compact);
}

void onGuiThread(std::function<void()> work)
{
    if (auto *app = QCoreApplication::instance()) {
        QMetaObject::invokeMethod(app, std::move(work), Qt::QueuedConnection);
    }
}
}

Bridge::Answer Bridge::callBlocking(const QString &method, const QJsonObject &args)
{
    char *text = athena_call(method.toUtf8().constData(), json(args).constData());
    const QJsonObject answer = QJsonDocument::fromJson(QByteArray(text)).object();
    athena_free(text);
    return {answer.value(QLatin1String("ok")), answer.value(QLatin1String("error")).toString()};
}

void Bridge::call(const QString &method, const QJsonObject &args, QObject *context, Callback callback)
{
    pool()->start([method, args, guard = QPointer<QObject>(context), callback = std::move(callback)] {
        const Answer answer = callBlocking(method, args);
        onGuiThread([guard, callback, answer] {
            if (guard) {
                callback(answer.value, answer.error);
            }
        });
    });
}

void Bridge::run(const QJsonObject &args, QObject *context, Listener listener)
{
    struct Run {
        QPointer<QObject> guard;
        Listener listener;
    };
    auto *thread = QThread::create([args, run = Run{context, std::move(listener)}]() mutable {
        athena_run(
            json(args).constData(),
            [](void *user, const char *text) {
                const auto *run = static_cast<Run *>(user);
                const QJsonObject event = QJsonDocument::fromJson(QByteArray(text)).object();
                onGuiThread([guard = run->guard, listener = run->listener, event] {
                    if (guard) {
                        listener(event);
                    }
                });
            },
            &run);
    });
    QObject::connect(thread, &QThread::finished, thread, &QObject::deleteLater);
    thread->start();
}

void Bridge::stopAfterStep()
{
    athena_stop_after_step();
}

int Bridge::executeReviewedAur(const QString &path)
{
    return athena_execute_reviewed_aur(path.toUtf8().constData());
}
