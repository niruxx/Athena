// How the desktop arranges windows. Athena draws its own title bar.
#pragma once

#include <QObject>
#include <QStringList>
#include <qqmlregistration.h>

class WindowFrame : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // "minimize", "maximize" and "close", in the desktop's order.
    Q_PROPERTY(QStringList left MEMBER m_left CONSTANT)
    Q_PROPERTY(QStringList right MEMBER m_right CONSTANT)
    // Tiling compositors draw their own straight borders.
    Q_PROPERTY(bool square MEMBER m_square CONSTANT)

public:
    explicit WindowFrame(QObject *parent = nullptr);

    // From KWin's letters, such as "HIAX". Public for tests.
    static QStringList fromKWin(const QString &letters);
    // From one side of GNOME's list, such as "icon:minimize,close".
    static QStringList fromGnome(const QString &side);

private:
    QStringList m_left;
    QStringList m_right;
    bool m_square = false;
};
