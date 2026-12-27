#include "request.h"

#include "bridge.h"

void Request::load(const QString &method, const QVariantMap &args)
{
    m_loading = true;
    m_error.clear();
    Q_EMIT changed();
    Bridge::call(method, QJsonObject::fromVariantMap(args), this, [this, generation = ++m_generation](const QJsonValue &value, const QString &error) {
        if (generation != m_generation) {
            return;
        }
        m_loading = false;
        m_loaded = true;
        m_error = error;
        if (error.isEmpty()) {
            m_value = value.toVariant();
        }
        Q_EMIT changed();
        if (error.isEmpty()) {
            Q_EMIT done(m_value);
        } else {
            Q_EMIT failed(error);
        }
    });
}

void Request::clear()
{
    ++m_generation;
    m_value.clear();
    m_error.clear();
    m_loading = m_loaded = false;
    Q_EMIT changed();
}
