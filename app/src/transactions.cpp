#include "transactions.h"

#include "bridge.h"
#include "settings.h"
#include "store.h"

#include <KLocalizedString>
#include <QJsonArray>
#include <QUrl>

using namespace Qt::StringLiterals;

namespace
{
QString summary(const QStringList &names)
{
    switch (names.size()) {
    case 1:
        return names.first();
    case 2:
        return i18nc("two package names", "%1 and %2", names.at(0), names.at(1));
    default:
        return i18np("%1 package", "%1 packages", names.size());
    }
}
}

Transactions *Transactions::instance()
{
    static Transactions *transactions = new Transactions;
    return transactions;
}

Transactions *Transactions::create(QQmlEngine *, QJSEngine *)
{
    QJSEngine::setObjectOwnership(instance(), QJSEngine::CppOwnership);
    return instance();
}

void Transactions::setPhase(Phase phase)
{
    m_phase = phase;
    Q_EMIT changed();
    if (phase == News || phase == Confirming || phase == Running) {
        Q_EMIT attentionNeeded();
    }
}

bool Transactions::begin(const QString &title, const QString &body, const QString &verb, bool destructive)
{
    if (m_phase != Idle && m_phase != Finished) {
        Q_EMIT Store::instance()->toast(i18n("Another transaction is still open. Finish it first."));
        Q_EMIT attentionNeeded();
        return false;
    }
    ++m_generation;
    m_title = title;
    m_body = body;
    m_verb = verb;
    m_destructive = destructive;
    m_plan.clear();
    m_commands.clear();
    m_changes.clear();
    m_titles.clear();
    m_request = {};
    m_aurNames.clear();
    m_notices.clear();
    m_noticesError.clear();
    m_message.clear();
    m_doneMessage = i18n("Completed");
    m_step.clear();
    m_fraction = -1;
    m_pendingUpdates = 0;
    m_steps = 0;
    m_fullUpgrade = m_ok = m_stopped = m_stopping = m_reviewed = false;
    m_snapshotTaken = m_continuing = false;
    m_log.clear();
    Q_EMIT logCleared();
    return true;
}

void Transactions::perform(const QString &kind, const QVariantList &records)
{
    if (records.isEmpty()) {
        return;
    }
    QMap<int, QJsonArray> groups;
    QJsonArray items;
    QStringList names;
    QHash<QString, QString> titles;
    bool pacman = false;
    for (const QVariant &value : records) {
        const QVariantMap record = value.toMap();
        const QString name = record.value(u"name"_s).toString();
        const QString key = record.value(u"sourceKey"_s).toString();
        const QString repository = record.value(u"repository"_s).toString();
        const int source = record.value(u"source"_s).toInt();
        const QString title = record.value(u"title"_s).toString();
        names.append(title.isEmpty() ? name : title);
        titles.insert(name, names.last());
        pacman |= key == "pacman"_L1;
        // Keep a Flatpak choice bound to its installation and branch.
        if (key == "flatpak"_L1 && (repository.contains(u':') || (kind == "install"_L1 && !repository.isEmpty()))) {
            items.append(QJsonObject{
                {u"source"_s, source},
                {u"name"_s, name},
                {u"repository"_s, repository},
                {u"installRef"_s, record.value(u"installRef"_s).toString()},
            });
        } else {
            groups[source].append(name);
        }
    }
    const QString what = summary(names);
    QString title, body, verb, done;
    if (kind == "install"_L1) {
        title = i18nc("@title %1 is a package or “3 packages”", "Install %1?", what);
        verb = i18nc("@action:button", "Install");
        done = i18n("Installed %1", what);
    } else if (kind == "remove"_L1) {
        title = i18nc("@title", "Remove %1?", what);
        body = i18n("Dependencies nothing else needs are removed too.");
        verb = i18nc("@action:button", "Remove");
        done = i18n("Removed %1", what);
    } else if (kind == "reinstall"_L1) {
        title = i18nc("@title", "Reinstall %1?", what);
        body = i18n("Downloads and installs the same version again.");
        verb = i18nc("@action:button", "Reinstall");
        done = i18n("Reinstalled %1", what);
    } else {
        title = pacman ? i18nc("@title", "Update the system?") : i18nc("@title", "Update %1?", what);
        body = i18n("Installs the newer version.");
        verb = i18nc("@action:button", "Update");
        done = pacman ? i18n("System updated") : i18n("Updated %1", what);
    }
    if (groups.size() + (items.isEmpty() ? 0 : 1) > 1) {
        body = i18n("Each source runs in order. If a command fails, the rest don't run.");
    }
    if (!begin(title, body, verb, kind == "remove"_L1)) {
        return;
    }
    m_doneMessage = done;
    m_titles = titles;
    QJsonArray list;
    for (auto group = groups.cbegin(); group != groups.cend(); ++group) {
        list.append(QJsonObject{{u"source"_s, group.key()}, {u"names"_s, group.value()}});
    }
    m_request = {{u"kind"_s, kind}, {u"groups"_s, list}, {u"items"_s, items}};
    // Any pacman update is a full system update.
    if (pacman && kind == "update"_L1) {
        checkNews();
    } else {
        prepare(u"prepare"_s, m_request);
    }
}

void Transactions::updateAll(int source)
{
    auto *store = Store::instance();
    QMap<int, int> counts;
    const RecordModel *updates = store->updates();
    for (int row = 0; row < updates->count(); ++row) {
        if (const int from = updates->value(row, RecordModel::Source).toInt(); source < 0 || from == source) {
            ++counts[from];
        }
    }
    QJsonArray groups;
    QStringList breakdown;
    int total = 0;
    bool pacman = false;
    for (auto count = counts.cbegin(); count != counts.cend(); ++count) {
        total += count.value();
        breakdown.append(i18nc("source name, number of updates", "%1: %2", store->sourceLabel(count.key()), count.value()));
        pacman |= count.key() == store->sourceIndex(u"pacman"_s);
        groups.append(QJsonObject{{u"source"_s, count.key()}, {u"names"_s, QJsonArray()}});
    }
    if (total == 0) {
        Q_EMIT store->toast(i18n("Everything is up to date."));
        return;
    }
    if (!begin(i18ncp("@title", "Install %1 update?", "Install %1 updates?", total), breakdown.join(u" · "_s), i18nc("@action:button", "Update"), false)) {
        return;
    }
    m_doneMessage = i18n("Updates installed");
    m_request = {{u"kind"_s, u"update"_s}, {u"groups"_s, groups}};
    if (pacman) {
        checkNews();
    } else {
        prepare(u"prepare"_s, m_request);
    }
}

void Transactions::checkNews()
{
    m_step = i18n("Checking Arch Linux news…");
    setPhase(Preparing);
    Bridge::call(u"news"_s, {}, this, [this, generation = m_generation](const QJsonValue &value, const QString &error) {
        if (generation != m_generation || m_phase != Preparing) {
            return;
        }
        for (const QJsonValue &item : value.toArray()) {
            if (Store::instance()->newsUnread(item[u"id"_s].toString())) {
                m_notices.append(item[u"title"_s].toString());
            }
        }
        m_noticesError = error;
        if (m_notices.isEmpty() && error.isEmpty()) {
            prepare(u"prepare"_s, m_request);
        } else {
            setPhase(News);
        }
    });
}

void Transactions::ignoreNews()
{
    if (m_phase == News) {
        prepare(u"prepare"_s, m_request);
    }
}

void Transactions::download(const QVariantList &records, const QUrl &folder, bool dependencies)
{
    QMap<int, QJsonArray> groups;
    for (const QVariant &value : records) {
        const QVariantMap record = value.toMap();
        groups[record.value(u"source"_s).toInt()].append(record.value(u"name"_s).toString());
    }
    QJsonArray list;
    for (auto group = groups.cbegin(); group != groups.cend(); ++group) {
        list.append(QJsonObject{{u"source"_s, group.key()}, {u"names"_s, group.value()}});
    }
    if (list.isEmpty() || !begin(i18nc("@title", "Download packages"), folder.toLocalFile(), i18nc("@action:button", "Download"), false)) {
        return;
    }
    m_doneMessage = i18n("Download complete");
    // Choosing what and where already was the confirmation.
    m_reviewed = true;
    prepare(u"prepare_download"_s, {{u"groups"_s, list}, {u"folder"_s, folder.toLocalFile()}, {u"dependencies"_s, dependencies}});
}

void Transactions::named(const QVariantMap &args, const QString &title, const QString &body, bool destructive)
{
    if (begin(title, body, i18nc("@action:button", "Continue"), destructive)) {
        prepare(u"prepare_named"_s, QJsonObject::fromVariantMap(args));
    }
}

void Transactions::buildReviewed(const QVariantMap &plan)
{
    // The snapshot from the batch's first part covers this one too.
    const bool snapshotTaken = m_continuing && m_snapshotTaken;
    if (begin(i18n("Build reviewed AUR packages"), QString(), i18nc("@action:button", "Continue"), false)) {
        m_snapshotTaken = snapshotTaken;
        m_reviewed = true;
        prepared(QJsonObject::fromVariantMap(plan));
    }
}

void Transactions::reviewAbandoned()
{
    m_continuing = false;
}

void Transactions::runPlan(const QVariantMap &plan, const QString &title, const QString &body, bool destructive, bool reviewed)
{
    if (begin(title, body, i18nc("@action:button", "Continue"), destructive)) {
        m_reviewed = reviewed;
        prepared(QJsonObject::fromVariantMap(plan));
    }
}

void Transactions::prepare(const QString &method, const QJsonObject &args)
{
    m_step = i18n("Working out what will change…");
    setPhase(Preparing);
    Bridge::call(method, args, this, [this, generation = m_generation](const QJsonValue &value, const QString &error) {
        if (generation != m_generation || m_phase != Preparing) {
            return;
        }
        error.isEmpty() ? prepared(value.toObject()) : fail(error);
    });
}

QVariantList Transactions::listChanges(const QJsonObject &plan) const
{
    QVariantList changes;
    if (m_request[u"kind"_s] != "update"_L1) {
        for (const QJsonValue &value : plan["changes"_L1].toArray()) {
            QVariantMap change = value.toObject().toVariantMap();
            const QString name = change.value(u"name"_s).toString();
            change.insert(u"title"_s, m_titles.value(name, name));
            changes.append(change);
        }
        return changes;
    }
    const RecordModel *updates = Store::instance()->updates();
    const auto add = [&](int source, const QStringList &names) {
        for (int row = 0; row < updates->count(); ++row) {
            const QString name = updates->value(row, RecordModel::Name).toString();
            // Those from the AUR are built later, after their review.
            if (updates->value(row, RecordModel::Source).toInt() != source || updates->value(row, RecordModel::SourceKey) == u"aur"_s
                || !(names.isEmpty() || names.contains(name))) {
                continue;
            }
            const QString title = updates->value(row, RecordModel::Title).toString();
            const QString from = updates->value(row, RecordModel::InstalledVersion).toString();
            const QString to = updates->value(row, RecordModel::AvailableVersion).toString();
            changes.append(QVariantMap{
                {u"action"_s, u"update"_s},
                {u"name"_s, name},
                {u"title"_s, title.isEmpty() ? name : title},
                {u"version"_s, from.isEmpty() || to.isEmpty() || from == to ? to : i18nc("old version → new version", "%1 → %2", from, to)},
                {u"extra"_s, false},
            });
        }
    };
    const int pacman = Store::instance()->sourceIndex(u"pacman"_s);
    for (const QJsonValue &group : m_request[u"groups"_s].toArray()) {
        const int source = group[u"source"_s].toInt();
        // Any pacman update is a full system update.
        add(source, source == pacman ? QStringList() : group[u"names"_s].toVariant().toStringList());
    }
    for (const QJsonValue &item : m_request[u"items"_s].toArray()) {
        add(item[u"source"_s].toInt(), {item[u"name"_s].toString()});
    }
    return changes;
}

void Transactions::prepared(const QJsonObject &plan)
{
    m_token = plan["token"_L1].toDouble();
    m_plan = plan["plan"_L1].toString();
    m_commands = plan["commands"_L1].toVariant().toStringList();
    m_changes = listChanges(plan);
    m_aurNames = plan["aur"_L1].toVariant().toStringList();
    m_fullUpgrade = plan["fullUpgrade"_L1].toBool();
    m_pendingUpdates = plan["pendingUpdates"_L1].toInt();
    if (plan["refused"_L1].toBool()) {
        if (m_title.endsWith(u'?')) {
            m_title.chop(1);
        }
        fail(m_destructive ? i18n("This can't be removed: other installed packages need it. Remove them first, or together with it.")
                           : i18n("This would break other installed packages. Updating the system first may help."));
        return;
    }
    if (m_commands.isEmpty()) {
        const QStringList aur = m_aurNames;
        m_phase = Idle;
        Q_EMIT changed();
        if (aur.isEmpty()) {
            Q_EMIT Store::instance()->toast(i18n("Nothing to do."));
        } else {
            // Reviewing the build files is the confirmation.
            Q_EMIT aurReviewRequested(aur);
        }
        return;
    }
    if (m_reviewed || Settings::instance()->flag(u"skipConfirmations"_s)) {
        run();
    } else {
        setPhase(Confirming);
    }
}

void Transactions::confirm()
{
    if (m_phase == Confirming) {
        run();
    }
}

void Transactions::run()
{
    const auto *settings = Settings::instance();
    const bool snapshot = settings->flag(u"snapshotBeforeTransactions"_s) && !m_snapshotTaken;
    m_step = i18n("Starting…");
    m_fraction = -1;
    // “Install Krita?” was the question.
    if (m_title.endsWith(u'?')) {
        m_title.chop(1);
    }
    setPhase(Running);
    const QJsonObject args{
        {u"token"_s, m_token},
        {u"title"_s, m_title},
        {u"snapshot"_s, snapshot},
        {u"logFolder"_s, settings->text(u"logFolder"_s)},
        {u"logLevel"_s, settings->text(u"logLevel"_s)},
    };
    Bridge::run(args, this, [this](const QJsonObject &event) {
        this->event(event);
    });
}

void Transactions::append(const QString &line)
{
    m_log += line + u'\n';
    Q_EMIT logAppended(line);
}

void Transactions::event(const QJsonObject &event)
{
    const QString type = event["type"_L1].toString();
    if (type == "started"_L1) {
        const int index = event["index"_L1].toInt();
        m_steps = event["count"_L1].toInt();
        const QString program = event["program"_L1].toString();
        m_step = m_steps > 1 ? i18n("Step %1 of %2: running %3…", index, m_steps, program) : i18n("Running %1…", program);
        m_fraction = -1;
        if (index > 1) {
            append(QString());
        }
        append(u"$ "_s + event["line"_L1].toString());
        Q_EMIT changed();
        Q_EMIT progressed();
    } else if (type == "output"_L1) {
        if (!event["hidden"_L1].toBool()) {
            append(event["text"_L1].toString());
        }
        if (const QString label = event["label"_L1].toString(); !label.isEmpty()) {
            m_step = label;
            if (event["fraction"_L1].isDouble()) {
                m_fraction = event["fraction"_L1].toDouble();
            }
            Q_EMIT progressed();
        }
    } else if (type == "finished"_L1) {
        m_ok = event["ok"_L1].toBool();
        m_stopped = event["stopped"_L1].toBool();
        m_message = event["message"_L1].toString();
        if (!m_ok && m_message.isEmpty()) {
            // What the package manager itself calls the error.
            QStringList errors;
            for (const QString &line : m_log.split(u'\n')) {
                for (const auto prefix : {"error: "_L1, "Error: "_L1, "E: "_L1}) {
                    if (line.startsWith(prefix) && !errors.contains(line.mid(prefix.size()))) {
                        errors.append(line.mid(prefix.size()));
                    }
                }
            }
            m_message = errors.mid(0, 5).join(u'\n');
        }
        m_step.clear();
        m_snapshotTaken = true;
        const QStringList aur = m_ok ? m_aurNames : QStringList();
        setPhase(Finished);
        Q_EMIT progressed();
        Q_EMIT finished(m_ok);
        auto *store = Store::instance();
        if (m_ok) {
            Q_EMIT store->toast(m_doneMessage);
        }
        Q_EMIT store->packagesChanged();
        if (!aur.isEmpty()) {
            m_phase = Idle;
            m_continuing = true;
            Q_EMIT changed();
            Q_EMIT aurReviewRequested(aur);
        } else if (m_ok && Settings::instance()->flag(u"closeOnSuccess"_s)) {
            close();
        }
    }
}

void Transactions::fail(const QString &error)
{
    m_ok = false;
    m_message = error;
    setPhase(Finished);
    Q_EMIT attentionNeeded();
}

void Transactions::cancel()
{
    if (m_phase == Preparing || m_phase == News || m_phase == Confirming) {
        ++m_generation;
        setPhase(Idle);
    }
}

void Transactions::stopAfterStep()
{
    if (m_phase == Running && !m_stopping) {
        m_stopping = true;
        Bridge::stopAfterStep();
        Q_EMIT changed();
    }
}

void Transactions::close()
{
    if (m_phase == Finished) {
        setPhase(Idle);
    }
}
