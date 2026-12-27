#include "recordmodel.h"

#include <QCollator>
#include <QMetaEnum>

namespace
{
constexpr int FirstRole = RecordModel::Key;
constexpr int StoredRoles = RecordModel::LastStored - FirstRole + 1;

// Role::InstalledVersion ↔ "installedVersion"
const QHash<int, QByteArray> &names()
{
    static const QHash<int, QByteArray> names = [] {
        QHash<int, QByteArray> names;
        const auto roles = QMetaEnum::fromType<RecordModel::Role>();
        for (int i = 0; i < roles.keyCount(); ++i) {
            QByteArray name = roles.key(i);
            if (name == "LastStored") {
                continue;
            }
            name[0] = char(std::tolower(name[0]));
            names.insert(roles.value(i), name);
        }
        return names;
    }();
    return names;
}

QString identity(QString name)
{
    if (name.endsWith(QLatin1String(".desktop"))) {
        name.chop(8);
    }
    return name.toLower();
}
}

RecordModel::RecordModel(QObject *parent)
    : QAbstractListModel(parent)
{
}

int RecordModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : count();
}

QHash<int, QByteArray> RecordModel::roleNames() const
{
    return names();
}

int RecordModel::roleFor(const QString &name)
{
    return names().key(name.toUtf8(), -1);
}

const QVariant &RecordModel::value(int row, Role role) const
{
    return m_rows.at(row).values.at(role - FirstRole);
}

QVariant RecordModel::data(const QModelIndex &index, int role) const
{
    if (!checkIndex(index, CheckIndexOption::IndexIsValid)) {
        return {};
    }
    if (role >= FirstRole && role <= LastStored) {
        return value(index.row(), Role(role));
    }
    switch (role) {
    case Checked:
        return m_checked.contains(value(index.row(), Key).toString());
    case Record:
        return get(index.row());
    case Qt::DisplayRole:
        return value(index.row(), Title);
    }
    return {};
}

double RecordModel::checkedBytes() const
{
    double bytes = 0;
    for (const QString &key : m_checked) {
        bytes += value(m_byKey.value(key), DownloadBytes).toDouble();
    }
    return bytes;
}

void RecordModel::setRecords(const QList<QVariantMap> &records)
{
    beginResetModel();
    m_rows.clear();
    m_rows.reserve(records.size());
    for (const QVariantMap &record : records) {
        Row row;
        row.values.resize(StoredRoles);
        for (int i = 0; i < StoredRoles; ++i) {
            row.values[i] = record.value(QString::fromLatin1(names().value(FirstRole + i)));
        }
        m_rows.append(std::move(row));
    }
    index();
    const QSet<QString> before = m_checked;
    m_checked.removeIf([this](const QString &key) {
        return !m_byKey.contains(key);
    });
    endResetModel();
    Q_EMIT countChanged();
    if (before != m_checked || !m_checked.isEmpty()) {
        Q_EMIT checkedChanged();
    }
}

void RecordModel::fill(const QVariantList &records)
{
    QList<QVariantMap> maps;
    for (const QVariant &record : records) {
        maps.append(record.toMap());
    }
    setRecords(maps);
}

void RecordModel::index()
{
    m_byKey.clear();
    m_byName.clear();
    for (int row = 0; row < m_rows.size(); ++row) {
        QStringList search{value(row, Title).toString(), value(row, Name).toString(), value(row, Summary).toString()};
        m_byKey.insert(value(row, Key).toString(), row);
        const auto name = [&](const QString &name) {
            if (!m_byName.contains(name)) {
                m_byName.insert(name, row);
            }
        };
        name(identity(value(row, Name).toString()));
        const QVariantList offers = value(row, Offers).toList();
        for (const QVariant &offer : offers) {
            const QString package = offer.toMap().value(QStringLiteral("name")).toString();
            search.append(package);
            name(identity(package));
        }
        m_rows[row].search = search.join(QLatin1Char('\n')).toLower();
    }
}

void RecordModel::setValue(int row, Role role, const QVariant &value)
{
    m_rows[row].values[role - FirstRole] = value;
}

void RecordModel::valuesChanged(const QList<int> &roles)
{
    if (!m_rows.isEmpty()) {
        Q_EMIT dataChanged(QAbstractListModel::index(0), QAbstractListModel::index(count() - 1), roles);
    }
}

QVariantMap RecordModel::get(int row) const
{
    QVariantMap record;
    if (row >= 0 && row < m_rows.size()) {
        for (int i = 0; i < StoredRoles; ++i) {
            record.insert(QString::fromLatin1(names().value(FirstRole + i)), m_rows.at(row).values.at(i));
        }
    }
    return record;
}

int RecordModel::find(const QString &name) const
{
    const auto key = m_byKey.constFind(name);
    return key != m_byKey.cend() ? *key : m_byName.value(identity(name), -1);
}

void RecordModel::setChecked(const QString &key, bool checked)
{
    setCheckedKeys({key}, checked);
}

void RecordModel::setCheckedKeys(const QStringList &keys, bool checked)
{
    const QSet<QString> before = m_checked;
    QSet<QString> linked;
    for (const QString &key : keys) {
        const auto row = m_byKey.constFind(key);
        if (row == m_byKey.cend()) {
            continue;
        }
        if (const QString source = value(*row, SourceKey).toString(); m_linked.contains(source)) {
            linked.insert(source);
        }
        checked ? (void)m_checked.insert(key) : (void)m_checked.remove(key);
    }
    for (int row = 0; !linked.isEmpty() && row < m_rows.size(); ++row) {
        if (linked.contains(value(row, SourceKey).toString())) {
            const QString key = value(row, Key).toString();
            checked ? (void)m_checked.insert(key) : (void)m_checked.remove(key);
        }
    }
    if (m_checked != before) {
        valuesChanged({Checked});
        Q_EMIT checkedChanged();
    }
}

void RecordModel::clearChecked()
{
    if (!m_checked.isEmpty()) {
        m_checked.clear();
        valuesChanged({Checked});
        Q_EMIT checkedChanged();
    }
}

QVariantList RecordModel::checkedRecords() const
{
    QVariantList records;
    for (int row = 0; row < m_rows.size(); ++row) {
        if (m_checked.contains(value(row, Key).toString())) {
            records.append(get(row));
        }
    }
    return records;
}

RecordFilter::RecordFilter(QObject *parent)
    : QSortFilterProxyModel(parent)
{
    setDynamicSortFilter(true);
    connect(this, &QAbstractItemModel::modelReset, this, &RecordFilter::countChanged);
    connect(this, &QAbstractItemModel::rowsInserted, this, &RecordFilter::countChanged);
    connect(this, &QAbstractItemModel::rowsRemoved, this, &RecordFilter::countChanged);
    // The same rows in another order: what's shown for a row number changed.
    connect(this, &QAbstractItemModel::layoutChanged, this, &RecordFilter::countChanged);
    connect(this, &RecordFilter::countChanged, this, &RecordFilter::allCheckedChanged);
}

void RecordFilter::setSourceModel(QAbstractItemModel *model)
{
    if (auto *previous = records()) {
        disconnect(previous, &RecordModel::checkedChanged, this, nullptr);
    }
    QSortFilterProxyModel::setSourceModel(model);
    if (auto *records = this->records()) {
        connect(records, &RecordModel::checkedChanged, this, &RecordFilter::allCheckedChanged);
    }
    resort();
}

int RecordFilter::rowCount(const QModelIndex &parent) const
{
    const int rows = QSortFilterProxyModel::rowCount(parent);
    return m_limit > 0 ? std::min(rows, m_limit) : rows;
}

void RecordFilter::refilter()
{
    if (m_limit > 0) {
        // Views only know about the first rows, so tell them to start over.
        beginResetModel();
        invalidate();
        endResetModel();
    } else {
        invalidateRowsFilter();
    }
    Q_EMIT changed();
    Q_EMIT countChanged();
}

void RecordFilter::resort()
{
    if (m_sortRole >= 0) {
        sort(0, m_descending ? Qt::DescendingOrder : Qt::AscendingOrder);
    }
}

#define FILTER_SETTER(Name, member, Type)                                                                                                                      \
    void RecordFilter::set##Name(Type value)                                                                                                                   \
    {                                                                                                                                                          \
        if (member != value) {                                                                                                                                 \
            member = value;                                                                                                                                    \
            refilter();                                                                                                                                        \
        }                                                                                                                                                      \
    }
FILTER_SETTER(Source, m_source, int)
FILTER_SETTER(Category, m_category, const QString &)
FILTER_SETTER(State, m_state, const QString &)
FILTER_SETTER(Kind, m_kind, const QString &)
FILTER_SETTER(AppsOnly, m_appsOnly, bool)
FILTER_SETTER(Limit, m_limit, int)
#undef FILTER_SETTER

void RecordFilter::setText(const QString &text)
{
    if (const QString needle = text.trimmed().toLower(); needle != m_text) {
        m_text = needle;
        refilter();
    }
}

void RecordFilter::setRepository(const QString &repository)
{
    if (const QString needle = repository.trimmed().toLower(); needle != m_repository) {
        m_repository = needle;
        refilter();
    }
}

void RecordFilter::setArchitecture(const QString &architecture)
{
    if (const QString needle = architecture.trimmed().toLower(); needle != m_architecture) {
        m_architecture = needle;
        refilter();
    }
}

void RecordFilter::setGroup(const QVariantMap &group)
{
    m_group = group;
    m_groupSource = group.value(QStringLiteral("source"), -1).toInt();
    const QStringList names = group.value(QStringLiteral("names")).toStringList();
    m_members = QSet<QString>(names.cbegin(), names.cend());
    refilter();
}

void RecordFilter::setSortKey(const QString &key)
{
    if (key != m_sortKey) {
        m_sortKey = key;
        m_sortRole = RecordModel::roleFor(key);
        resort();
        Q_EMIT changed();
    }
}

void RecordFilter::setDescending(bool descending)
{
    if (descending != m_descending) {
        m_descending = descending;
        resort();
        Q_EMIT changed();
    }
}

void RecordFilter::sortBy(const QString &key)
{
    if (key == m_sortKey) {
        setDescending(!m_descending);
    } else {
        m_descending = false;
        setSortKey(key);
    }
}

bool RecordFilter::filterAcceptsRow(int row, const QModelIndex &) const
{
    const auto *model = records();
    if (!model) {
        return true;
    }
    using R = RecordModel;
    if (!m_text.isEmpty() && !model->searchText(row).contains(m_text)) {
        return false;
    }
    if (m_appsOnly && !model->value(row, R::IsApp).toBool()) {
        return false;
    }
    if (!m_state.isEmpty() && model->value(row, R::Installed).toBool() != (m_state == QLatin1String("installed"))) {
        return false;
    }
    if (!m_kind.isEmpty()) {
        const QString key = model->value(row, R::SourceKey).toString();
        const bool sandboxed = key == QLatin1String("flatpak") || key == QLatin1String("snap");
        if (m_kind == QLatin1String("system") ? sandboxed : key != m_kind) {
            return false;
        }
    }
    if (!m_category.isEmpty() && !model->value(row, R::Categories).toStringList().contains(m_category)) {
        return false;
    }
    if (!m_group.isEmpty() && (model->value(row, R::Source).toInt() != m_groupSource || !m_members.contains(model->value(row, R::Name).toString()))) {
        return false;
    }
    const auto matches = [this](const QVariant &source, const QString &repository, const QString &architecture) {
        return (m_source < 0 || source.toInt() == m_source) && (m_repository.isEmpty() || repository.contains(m_repository, Qt::CaseInsensitive))
            && (m_architecture.isEmpty() || architecture.compare(m_architecture, Qt::CaseInsensitive) == 0);
    };
    // An application matches when one of its offers does.
    const QVariantList offers = model->value(row, R::Offers).toList();
    if (offers.isEmpty()) {
        return matches(model->value(row, R::Source), model->value(row, R::Repository).toString(), model->value(row, R::Architecture).toString());
    }
    return std::any_of(offers.cbegin(), offers.cend(), [&](const QVariant &value) {
        const QVariantMap offer = value.toMap();
        return matches(offer.value(QStringLiteral("source")),
                       offer.value(QStringLiteral("repository")).toString(),
                       offer.value(QStringLiteral("architecture")).toString());
    });
}

bool RecordFilter::lessThan(const QModelIndex &left, const QModelIndex &right) const
{
    const QVariant a = left.data(m_sortRole), b = right.data(m_sortRole);
    if (a.typeId() == QMetaType::Double || a.typeId() == QMetaType::LongLong || a.typeId() == QMetaType::Int || a.typeId() == QMetaType::Bool) {
        if (a.toDouble() != b.toDouble()) {
            return a.toDouble() < b.toDouble();
        }
    } else {
        // "2.9" before "2.10"
        static const QCollator collator = [] {
            QCollator collator;
            collator.setNumericMode(true);
            collator.setCaseSensitivity(Qt::CaseInsensitive);
            return collator;
        }();
        if (const int order = collator.compare(a.toString(), b.toString())) {
            return order < 0;
        }
    }
    return left.row() < right.row();
}

int RecordFilter::hiddenByAppsOnly() const
{
    const auto *model = records();
    int hidden = 0;
    for (int row = 0; m_appsOnly && model && row < model->count(); ++row) {
        hidden += !model->value(row, RecordModel::IsApp).toBool();
    }
    return hidden;
}

bool RecordFilter::allChecked() const
{
    for (int row = 0; row < rowCount(); ++row) {
        if (!index(row, 0).data(RecordModel::Checked).toBool()) {
            return false;
        }
    }
    return rowCount() > 0;
}

QVariantMap RecordFilter::get(int row) const
{
    return row >= 0 && row < rowCount() ? index(row, 0).data(RecordModel::Record).toMap() : QVariantMap();
}

int RecordFilter::rowOf(const QString &key) const
{
    for (int row = 0; row < rowCount(); ++row) {
        if (index(row, 0).data(RecordModel::Key).toString() == key) {
            return row;
        }
    }
    return -1;
}

void RecordFilter::checkAll(bool checked)
{
    QStringList keys;
    for (int row = 0; row < rowCount(); ++row) {
        keys.append(index(row, 0).data(RecordModel::Key).toString());
    }
    if (auto *model = records()) {
        model->setCheckedKeys(keys, checked);
    }
}
