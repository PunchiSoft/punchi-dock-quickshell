// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QAbstractListModel>
#include <QStringList>
#include <QVariantMap>

class SystemTrayItemModel final : public QAbstractListModel
{
public:
    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    void upsert(const QString &key, QVariantMap values, const QStringList &order);
    void remove(const QString &key);

private:
    int rowForKey(const QString &key) const;

    struct Row {
        QString key;
        QVariantMap values;
    };
    QList<Row> m_rows;
};
