// Requests to the Rust service layer (crates/athena-bridge).
#pragma once

#include <QJsonObject>
#include <QJsonValue>
#include <QObject>
#include <functional>

namespace Bridge
{
struct Answer {
    QJsonValue value;
    QString error;
};
using Callback = std::function<void(const QJsonValue &value, const QString &error)>;
using Listener = std::function<void(const QJsonObject &event)>;

// Runs on a worker thread; `callback` runs on the GUI thread unless
// `context` is gone by then.
void call(const QString &method, const QJsonObject &args, QObject *context, Callback callback);
// Blocks. For worker threads.
Answer callBlocking(const QString &method, const QJsonObject &args = {});
// Runs a plan by its token; `listener` gets each event on the GUI thread.
void run(const QJsonObject &args, QObject *context, Listener listener);
void stopAfterStep();
int executeReviewedAur(const QString &path);
}
