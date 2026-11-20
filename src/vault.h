#pragma once

#include <QObject>
#include <QSqlDatabase>
#include <QUrl>
#include <QVariantList>

class Vault : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString path READ path NOTIFY changed)
    Q_PROPERTY(QString message READ message NOTIFY changed)
    Q_PROPERTY(QVariantList notes READ notes NOTIFY notesChanged)
public:
    explicit Vault(QObject *parent = nullptr);
    ~Vault() override;
    QString path() const { return m_path; }
    QString message() const { return m_message; }
    QVariantList notes() const { return m_notes; }
    Q_INVOKABLE bool useFolder(const QUrl &url);
    Q_INVOKABLE QUrl createNote(const QString &date, const QString &title);
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void search(const QString &query, const QString &date = QString());
    Q_INVOKABLE QString today() const;
    Q_INVOKABLE QStringList noteDates() const;
    Q_INVOKABLE bool contains(const QUrl &url) const;
signals:
    void changed();
    void notesChanged();
private:
    void report(const QString &message);
    QString m_path;
    QString m_message;
    QString m_connection;
    QSqlDatabase m_db;
    QVariantList m_notes;
    QString m_query;
    QString m_date;
};
