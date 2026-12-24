// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QObject>
#include <QUrl>
#include <QtQml/qqmlregistration.h>

// Starts a system drag of a local file, so the application under the pointer
// decides what to do with it.
class FileDragSource : public QObject
{
    Q_OBJECT
    QML_ELEMENT
public:
    explicit FileDragSource(QObject *parent = nullptr);
    Q_INVOKABLE void start(const QUrl &url, const QString &iconName);
private:
    bool m_dragging = false;
};
