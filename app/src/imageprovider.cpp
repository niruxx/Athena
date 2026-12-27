#include "imageprovider.h"

#include "bridge.h"

#include <QImageReader>
#include <QRunnable>
#include <QUrl>
#include <atomic>

using namespace Qt::StringLiterals;

namespace
{
class Response : public QQuickImageResponse, public QRunnable
{
public:
    Response(const QString &id, const QSize &size)
        : m_screenshot(id.startsWith("screenshot/"_L1))
        , m_location(QUrl::fromPercentEncoding(id.section(u'/', 1).toUtf8()))
        , m_size(size)
    {
        setAutoDelete(false);
    }

    QQuickTextureFactory *textureFactory() const override { return QQuickTextureFactory::textureFactoryForImage(m_image); }
    QString errorString() const override { return m_error; }
    // Scrolled away: don't bother fetching.
    void cancel() override { m_cancelled = true; }

    void run() override
    {
        if (!m_cancelled) {
            load();
        }
        Q_EMIT finished();
    }

private:
    void load()
    {
        // Not every Qt build reads JPEG XL, which some catalogs use.
        for (const bool convert : {false, true}) {
            const Bridge::Answer answer = Bridge::callBlocking(u"image"_s, {{u"location"_s, m_location}, {u"screenshot"_s, m_screenshot}, {u"convert"_s, convert}});
            m_error = answer.error;
            if (!m_error.isEmpty()) {
                return;
            }
            QImageReader reader(answer.value.toString());
            reader.setAutoTransform(true);
            const QSize full = reader.size();
            const QSize wanted(m_size.width() > 0 ? m_size.width() : full.width(), m_size.height() > 0 ? m_size.height() : full.height());
            if (full.isValid() && (full.width() > wanted.width() || full.height() > wanted.height())) {
                reader.setScaledSize(full.scaled(wanted, Qt::KeepAspectRatio));
            }
            if (reader.read(&m_image)) {
                return;
            }
            m_error = reader.errorString();
        }
    }

    const bool m_screenshot;
    const QString m_location;
    const QSize m_size;
    QImage m_image;
    QString m_error;
    std::atomic_bool m_cancelled = false;
};
}

ImageProvider::ImageProvider()
{
    m_pool.setMaxThreadCount(6);
}

QQuickImageResponse *ImageProvider::requestImageResponse(const QString &id, const QSize &size)
{
    auto *response = new Response(id, size);
    m_pool.start(response);
    return response;
}
