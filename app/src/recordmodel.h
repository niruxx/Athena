// Lists of packages and applications, and filtering and sorting them.
#pragma once

#include <QAbstractListModel>
#include <QJsonArray>
#include <QSet>
#include <QSortFilterProxyModel>
#include <qqmlregistration.h>

class RecordModel : public QAbstractListModel
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(int checkedCount READ checkedCount NOTIFY checkedChanged)
    Q_PROPERTY(double checkedBytes READ checkedBytes NOTIFY checkedChanged)

public:
    enum Role {
        Key = Qt::UserRole + 1,
        Source,
        SourceKey,
        Name,
        Title,
        Summary,
        Icon,
        IsApp,
        Installed,
        InstalledVersion,
        AvailableVersion,
        Architecture,
        Repository,
        Size,
        SizeBytes,
        DownloadSize,
        DownloadBytes,
        InstallRef,
        Homepage,
        Rank,
        Category,
        Categories,
        Changes,
        Licenses,
        Released,
        HasScreenshots,
        Offers,
        LastStored = Offers,
        Checked,
        Record,
    };
    Q_ENUM(Role)

    explicit RecordModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    int count() const { return m_rows.size(); }
    int checkedCount() const { return m_checked.size(); }
    double checkedBytes() const;

    void setRecords(const QList<QVariantMap> &records);
    // Changes one value of a record already in the model.
    void setValue(int row, Role role, const QVariant &value);
    // Tells views about setValue() calls, all at once.
    void valuesChanged(const QList<int> &roles);
    // Sources whose packages are checked all together or not at all: pacman
    // can't upgrade some packages and not others.
    void setLinkedSources(const QStringList &keys) { m_linked = keys; }

    const QVariant &value(int row, Role role) const;
    const QString &searchText(int row) const { return m_rows.at(row).search; }
    static int roleFor(const QString &name);

    Q_INVOKABLE QVariantMap get(int row) const;
    // The row for a record key, package name, or application ID; -1 if none.
    Q_INVOKABLE int find(const QString &name) const;
    Q_INVOKABLE void setChecked(const QString &key, bool checked);
    Q_INVOKABLE void clearChecked();
    // For lists put together in QML.
    Q_INVOKABLE void fill(const QVariantList &records);
    Q_INVOKABLE QVariantList checkedRecords() const;
    void setCheckedKeys(const QStringList &keys, bool checked);

Q_SIGNALS:
    void countChanged();
    void checkedChanged();

private:
    struct Row {
        QList<QVariant> values;
        QString search;
    };
    void index();

    QList<Row> m_rows;
    QHash<QString, int> m_byKey;
    QHash<QString, int> m_byName;
    QSet<QString> m_checked;
    QStringList m_linked;
};

class RecordFilter : public QSortFilterProxyModel
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString text READ text WRITE setText NOTIFY changed)
    Q_PROPERTY(int source READ source WRITE setSource NOTIFY changed)
    Q_PROPERTY(QString category READ category WRITE setCategory NOTIFY changed)
    Q_PROPERTY(QString repository READ repository WRITE setRepository NOTIFY changed)
    Q_PROPERTY(QString architecture READ architecture WRITE setArchitecture NOTIFY changed)
    // "", "installed", or "available"
    Q_PROPERTY(QString state READ state WRITE setState NOTIFY changed)
    // "", "system" (everything but Flatpak and Snap), or "flatpak"
    Q_PROPERTY(QString kind READ kind WRITE setKind NOTIFY changed)
    Q_PROPERTY(bool appsOnly READ appsOnly WRITE setAppsOnly NOTIFY changed)
    // {source, names}: only this group's members. Empty: no group filter.
    Q_PROPERTY(QVariantMap group READ group WRITE setGroup NOTIFY changed)
    Q_PROPERTY(QString sortKey READ sortKey WRITE setSortKey NOTIFY changed)
    Q_PROPERTY(bool descending READ descending WRITE setDescending NOTIFY changed)
    Q_PROPERTY(int limit READ limit WRITE setLimit NOTIFY changed)
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(int hiddenByAppsOnly READ hiddenByAppsOnly NOTIFY countChanged)
    Q_PROPERTY(bool allChecked READ allChecked NOTIFY allCheckedChanged)

public:
    explicit RecordFilter(QObject *parent = nullptr);

    QString text() const { return m_text; }
    void setText(const QString &text);
    int source() const { return m_source; }
    void setSource(int source);
    QString category() const { return m_category; }
    void setCategory(const QString &category);
    QString repository() const { return m_repository; }
    void setRepository(const QString &repository);
    QString architecture() const { return m_architecture; }
    void setArchitecture(const QString &architecture);
    QString state() const { return m_state; }
    void setState(const QString &state);
    QString kind() const { return m_kind; }
    void setKind(const QString &kind);
    bool appsOnly() const { return m_appsOnly; }
    void setAppsOnly(bool appsOnly);
    QVariantMap group() const { return m_group; }
    void setGroup(const QVariantMap &group);
    QString sortKey() const { return m_sortKey; }
    void setSortKey(const QString &key);
    bool descending() const { return m_descending; }
    void setDescending(bool descending);
    int limit() const { return m_limit; }
    void setLimit(int limit);
    int count() const { return rowCount(); }
    int hiddenByAppsOnly() const;
    bool allChecked() const;

    void setSourceModel(QAbstractItemModel *model) override;
    int rowCount(const QModelIndex &parent = {}) const override;

    Q_INVOKABLE QVariantMap get(int row) const;
    Q_INVOKABLE int rowOf(const QString &key) const;
    Q_INVOKABLE void checkAll(bool checked);
    Q_INVOKABLE void sortBy(const QString &key);

Q_SIGNALS:
    void changed();
    void countChanged();
    void allCheckedChanged();

protected:
    bool filterAcceptsRow(int row, const QModelIndex &parent) const override;
    bool lessThan(const QModelIndex &left, const QModelIndex &right) const override;

private:
    void refilter();
    void resort();
    RecordModel *records() const { return qobject_cast<RecordModel *>(sourceModel()); }

    QString m_text, m_category, m_repository, m_architecture, m_state, m_kind;
    int m_source = -1;
    bool m_appsOnly = false;
    QVariantMap m_group;
    QSet<QString> m_members;
    int m_groupSource = -1;
    QString m_sortKey;
    int m_sortRole = -1;
    bool m_descending = false;
    int m_limit = 0;
};
