#pragma once

#include <QObject>
#include <QFutureWatcher>
#include <QSqlDatabase>
#include <QUrl>
#include <QVariantList>

class Vault : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString path READ path NOTIFY changed)
    Q_PROPERTY(QString message READ message NOTIFY changed)
    Q_PROPERTY(QString remote READ remote NOTIFY changed)
    Q_PROPERTY(QVariantList notes READ notes NOTIFY notesChanged)
    Q_PROPERTY(bool syncing READ syncing NOTIFY changed)
public:
    explicit Vault(QObject *parent = nullptr);
    ~Vault() override;
    QString path() const { return m_path; }
    QString message() const { return m_message; }
    QString remote() const;
    QVariantList notes() const { return m_notes; }
    bool syncing() const { return m_syncing; }
    Q_INVOKABLE bool useFolder(const QUrl &url);
    Q_INVOKABLE QUrl createNote(const QString &date, const QString &title);
    QUrl moveNote(const QUrl &url, const QString &date);
    QUrl trashNote(const QUrl &url);
    Q_INVOKABLE bool restoreNote(const QUrl &url);
    QUrl relocatedNote(const QUrl &url) const;
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void search(const QString &query, const QString &date = QString(), bool trash = false);
    Q_INVOKABLE bool setRemote(const QString &remote);
    Q_INVOKABLE void sync();
    Q_INVOKABLE QString today() const;
    Q_INVOKABLE QStringList noteDates() const;
    Q_INVOKABLE bool contains(const QUrl &url) const;
    static QString syncFolder(const QString &path, const QString &remote);
signals:
    void changed();
    void notesChanged();
    void syncFinished(bool success);
private:
    friend class Backend;
    void report(const QString &message);
    QString writeLockPath() const;
    QString relativeNotePath(const QUrl &url) const;
    QUrl relocateNote(const QUrl &url, const QString &sourceArea, const QString &targetArea, const QString &date);
    QString settingsKey() const;
    QString m_path;
    QString m_message;
    QString m_connection;
    QSqlDatabase m_db;
    QVariantList m_notes;
    QString m_query;
    QString m_date;
    bool m_searchTrash = false;
    bool m_syncing = false;
    QFutureWatcher<QString> m_syncWatcher;
};
