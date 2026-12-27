// Application icons and screenshots: image://athena/icon/<location> and
// image://athena/screenshot/<location>.
#pragma once

#include <QQuickAsyncImageProvider>
#include <QThreadPool>

class ImageProvider : public QQuickAsyncImageProvider
{
public:
    ImageProvider();
    QQuickImageResponse *requestImageResponse(const QString &id, const QSize &size) override;

private:
    QThreadPool m_pool;
};
