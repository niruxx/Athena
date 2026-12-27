// Changes to the system, one at a time: checking, confirming, running.
#pragma once

#include <QJSEngine>
#include <QJsonObject>
#include <QObject>
#include <QQmlEngine>
#include <QVariant>

class Transactions : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(Phase phase READ phase NOTIFY changed)
    Q_PROPERTY(bool running READ running NOTIFY changed)
    Q_PROPERTY(QString title READ title NOTIFY changed)
    Q_PROPERTY(QString body READ body NOTIFY changed)
    // The label for the button that goes ahead.
    Q_PROPERTY(QString verb READ verb NOTIFY changed)
    Q_PROPERTY(bool destructive READ destructive NOTIFY changed)
    // What the package managers say will change, and the exact commands.
    Q_PROPERTY(QString plan READ plan NOTIFY changed)
    Q_PROPERTY(QStringList commands READ commands NOTIFY changed)
    // Each package that changes: action, name, title, version and whether it's
    // extra (nobody asked for it by name). Empty when that isn't known.
    Q_PROPERTY(QVariantList changes READ changes NOTIFY changed)
    Q_PROPERTY(bool fullUpgrade READ fullUpgrade NOTIFY changed)
    Q_PROPERTY(int pendingUpdates READ pendingUpdates NOTIFY changed)
    // Packages built from the AUR once this finishes, after a review.
    Q_PROPERTY(QStringList aurNames READ aurNames NOTIFY changed)
    // Unread notices, or why they couldn't be checked.
    Q_PROPERTY(QStringList notices READ notices NOTIFY changed)
    Q_PROPERTY(QString noticesError READ noticesError NOTIFY changed)
    Q_PROPERTY(QString step READ step NOTIFY progressed)
    Q_PROPERTY(double fraction READ fraction NOTIFY progressed)
    Q_PROPERTY(QString log READ log NOTIFY logCleared)
    Q_PROPERTY(bool ok READ ok NOTIFY changed)
    Q_PROPERTY(bool stopped READ stopped NOTIFY changed)
    Q_PROPERTY(bool stopping READ stopping NOTIFY changed)
    Q_PROPERTY(bool severalSteps READ severalSteps NOTIFY changed)
    Q_PROPERTY(QString message READ message NOTIFY changed)

public:
    enum Phase { Idle, Preparing, News, Confirming, Running, Finished };
    Q_ENUM(Phase)

    static Transactions *instance();
    static Transactions *create(QQmlEngine *, QJSEngine *);

    Phase phase() const { return m_phase; }
    bool running() const { return m_phase == Running; }
    QString title() const { return m_title; }
    QString body() const { return m_body; }
    QString verb() const { return m_verb; }
    bool destructive() const { return m_destructive; }
    QString plan() const { return m_plan; }
    QStringList commands() const { return m_commands; }
    QVariantList changes() const { return m_changes; }
    bool fullUpgrade() const { return m_fullUpgrade; }
    int pendingUpdates() const { return m_pendingUpdates; }
    QStringList aurNames() const { return m_aurNames; }
    QStringList notices() const { return m_notices; }
    QString noticesError() const { return m_noticesError; }
    QString step() const { return m_step; }
    double fraction() const { return m_fraction; }
    QString log() const { return m_log; }
    bool ok() const { return m_ok; }
    bool stopped() const { return m_stopped; }
    bool stopping() const { return m_stopping; }
    bool severalSteps() const { return m_steps > 1; }
    QString message() const { return m_message; }

    // `kind`: install, remove, reinstall, or update. `records` as the models
    // give them; several sources run in order.
    Q_INVOKABLE void perform(const QString &kind, const QVariantList &records);
    // Everything one source has, or with -1 every source with updates.
    Q_INVOKABLE void updateAll(int source = -1);
    Q_INVOKABLE void download(const QVariantList &records, const QUrl &folder, bool dependencies);
    // One of the service layer's named changes ("prepare_named").
    Q_INVOKABLE void named(const QVariantMap &args, const QString &title, const QString &body, bool destructive = false);
    // A plan another page prepared. `reviewed`: the user already approved it
    // in detail, so don't ask again.
    Q_INVOKABLE void runPlan(const QVariantMap &plan, const QString &title, const QString &body, bool destructive = false, bool reviewed = false);
    // AUR packages whose every build file was approved, on their own or as
    // the rest of a batch.
    Q_INVOKABLE void buildReviewed(const QVariantMap &plan);
    // The review was closed without building: the batch ends there.
    Q_INVOKABLE void reviewAbandoned();

    Q_INVOKABLE void confirm();
    Q_INVOKABLE void ignoreNews();
    Q_INVOKABLE void cancel();
    // Finishes the running command, then stops.
    Q_INVOKABLE void stopAfterStep();
    Q_INVOKABLE void close();

Q_SIGNALS:
    void changed();
    void progressed();
    void logCleared();
    void logAppended(const QString &text);
    // The window should show the transaction.
    void attentionNeeded();
    void aurReviewRequested(const QStringList &names);
    void finished(bool ok);

private:
    Transactions() = default;
    bool begin(const QString &title, const QString &body, const QString &verb, bool destructive);
    void prepare(const QString &method, const QJsonObject &args);
    void checkNews();
    void prepared(const QJsonObject &plan);
    QVariantList listChanges(const QJsonObject &plan) const;
    void run();
    void event(const QJsonObject &event);
    void setPhase(Phase phase);
    void fail(const QString &error);
    void append(const QString &line);

    Phase m_phase = Idle;
    int m_generation = 0;
    QString m_title, m_body, m_verb, m_plan, m_step, m_log, m_message, m_doneMessage, m_noticesError;
    QStringList m_commands, m_aurNames, m_notices, m_unreadIds;
    QVariantList m_changes;
    QHash<QString, QString> m_titles;
    QJsonObject m_request;
    double m_token = 0;
    double m_fraction = -1;
    int m_pendingUpdates = 0;
    int m_steps = 0;
    bool m_destructive = false, m_fullUpgrade = false, m_ok = false, m_stopped = false, m_stopping = false, m_reviewed = false;
    // The AUR part of a batch shares the snapshot taken for the first part.
    bool m_snapshotTaken = false, m_continuing = false;
};
