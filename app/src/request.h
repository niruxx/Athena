// A question to the service layer, for QML:
//
//     Request { id: details; onDone: value => … }
//     details.load("details", {source: 0, name: "krita"})
#pragma once

#include <QObject>
#include <QVariant>
#include <qqmlregistration.h>

class Request : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QVariant value READ value NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)
    Q_PROPERTY(bool loading READ loading NOTIFY changed)
    // There's been an answer, even if a newer one is on its way.
    Q_PROPERTY(bool loaded READ loaded NOTIFY changed)

public:
    using QObject::QObject;

    QVariant value() const { return m_value; }
    QString error() const { return m_error; }
    bool loading() const { return m_loading; }
    bool loaded() const { return m_loaded; }

    // A newer load() makes an earlier one's answer irrelevant.
    Q_INVOKABLE void load(const QString &method, const QVariantMap &args = {});
    Q_INVOKABLE void clear();

Q_SIGNALS:
    void changed();
    void done(const QVariant &value);
    void failed(const QString &error);

private:
    QVariant m_value;
    QString m_error;
    bool m_loading = false;
    bool m_loaded = false;
    int m_generation = 0;
};
