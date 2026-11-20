#include "vault.h"

#include <QCryptographicHash>
#include <QDate>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QRegularExpression>
#include <QSettings>
#include <QSqlError>
#include <QSqlQuery>
#include <QStandardPaths>
#include <QUuid>

namespace {
const QString marker = QStringLiteral(".nimble-vault");
bool validDate(const QString &s) {
    return QDate::fromString(s, Qt::ISODate).isValid()
        && QDate::fromString(s, Qt::ISODate).toString(Qt::ISODate) == s;
}
}

Vault::Vault(QObject *parent) : QObject(parent) {}

Vault::~Vault() {
    if (m_db.isValid()) m_db.close();
    m_db = QSqlDatabase();
    if (!m_connection.isEmpty()) QSqlDatabase::removeDatabase(m_connection);
}

void Vault::report(const QString &s) { m_message = s; emit changed(); }
QString Vault::today() const { return QDate::currentDate().toString(Qt::ISODate); }

bool Vault::useFolder(const QUrl &url) {
    if (!url.isLocalFile()) { report("Choose a local folder."); return false; }
    QDir dir(url.toLocalFile());
    if (!dir.exists() && !QDir().mkpath(dir.absolutePath())) {
        report("Could not create the notes folder."); return false;
    }
    const bool managed = QFileInfo::exists(dir.filePath(marker));
    if (!managed && !dir.entryList(QDir::AllEntries | QDir::Hidden | QDir::NoDotAndDotDot).isEmpty()) {
        report("Choose an empty folder or an existing Nimble vault."); return false;
    }
    if (!managed) {
        QFile file(dir.filePath(marker));
        if (!file.open(QIODevice::WriteOnly | QIODevice::NewOnly) || file.write("Nimble vault v1\n") < 0) {
            report("Could not initialize the notes folder."); return false;
        }
    }
    if (QFileInfo(dir.filePath("notes")).isSymLink() || !dir.mkpath("notes")) {
        report("The notes directory must be a writable folder inside the vault."); return false;
    }
    m_path = dir.canonicalPath();
    QSettings().setValue("vaultPath", m_path);
    if (m_db.isValid()) m_db.close();
    m_db = QSqlDatabase();
    if (!m_connection.isEmpty()) QSqlDatabase::removeDatabase(m_connection);
    m_connection = QUuid::createUuid().toString(QUuid::WithoutBraces);
    m_db = QSqlDatabase::addDatabase("QSQLITE", m_connection);
    const QString cache = QStandardPaths::writableLocation(QStandardPaths::CacheLocation);
    QDir().mkpath(cache);
    const QString hash = QString::fromLatin1(QCryptographicHash::hash(m_path.toUtf8(), QCryptographicHash::Sha256).toHex());
    m_db.setDatabaseName(QDir(cache).filePath(hash + ".sqlite"));
    if (!m_db.open()) { report("Notes opened, but the search database could not be opened: " + m_db.lastError().text()); return true; }
    QSqlQuery q(m_db);
    q.exec("PRAGMA busy_timeout=3000");
    if (!q.exec("CREATE VIRTUAL TABLE IF NOT EXISTS notes USING fts5(path UNINDEXED, title, body, date UNINDEXED, modified UNINDEXED)")) {
        report("Search requires SQLite FTS5: " + q.lastError().text()); return true;
    }
    report({});
    refresh();
    return true;
}

bool Vault::contains(const QUrl &url) const {
    const QString canonical = QFileInfo(url.toLocalFile()).canonicalFilePath();
    return !m_path.isEmpty() && url.isLocalFile() && canonical.startsWith(m_path + "/notes/");
}

QUrl Vault::createNote(const QString &date, const QString &title) {
    if (m_path.isEmpty()) { report("Choose a notes folder first."); return {}; }
    if (!validDate(date)) { report("Use a valid date in YYYY-MM-DD format."); return {}; }
    QDir dir(m_path + "/notes/" + date);
    if (QFileInfo(m_path + "/notes").isSymLink() || QFileInfo(dir.path()).isSymLink()
        || !QDir().mkpath(dir.path())) { report("Could not create the date folder."); return {}; }
    const QString cleanTitle = title.simplified().left(160);
    const QString heading = cleanTitle.isEmpty() ? "Untitled" : cleanTitle;
    const QString filePath = dir.filePath(QUuid::createUuid().toString(QUuid::WithoutBraces) + ".md");
    QFile file(filePath);
    const QByteArray content = ("# " + heading + "\n\n").toUtf8();
    if (!file.open(QIODevice::WriteOnly | QIODevice::NewOnly) || file.write(content) != content.size() || !file.flush()) {
        report("Could not create the note."); return {};
    }
    file.close();
    report({});
    refresh();
    return QUrl::fromLocalFile(filePath);
}

void Vault::refresh() {
    if (m_path.isEmpty() || !m_db.isOpen()) return;
    if (!m_db.transaction()) { report("Search is busy. Try again shortly."); return; }
    QSqlQuery q(m_db);
    if (!q.exec("DELETE FROM notes")) { m_db.rollback(); report(q.lastError().text()); return; }
    QDirIterator files(m_path + "/notes", {"*.md", "*.markdown"}, QDir::Files | QDir::NoSymLinks, QDirIterator::Subdirectories);
    int skipped = 0;
    while (files.hasNext()) {
        const QString path = files.next();
        const QString relative = QDir(m_path).relativeFilePath(path);
        QFile file(path);
        if (QFileInfo(path).canonicalFilePath() != path || file.size() > 2 * 1024 * 1024
            || !file.open(QIODevice::ReadOnly)) { ++skipped; continue; }
        const QString body = QString::fromUtf8(file.readAll());
        QString title = body.section('\n', 0, 0).trimmed();
        title.remove(QRegularExpression("^#+\\s*"));
        if (title.isEmpty()) title = QFileInfo(path).completeBaseName();
        const QString date = relative.section('/', 1, 1);
        q.prepare("INSERT INTO notes(path,title,body,date,modified) VALUES(?,?,?,?,?)");
        q.addBindValue(relative); q.addBindValue(title.left(200)); q.addBindValue(body);
        q.addBindValue(validDate(date) ? date : QString());
        q.addBindValue(QFileInfo(file).lastModified().toMSecsSinceEpoch());
        if (!q.exec()) { m_db.rollback(); report("Index failed: " + q.lastError().text()); return; }
    }
    if (!m_db.commit()) { report("Could not finish updating search."); return; }
    search(m_query, m_date);
    if (skipped) report(QString("%1 unreadable or large notes omitted from search; files are unchanged.").arg(skipped));
}

void Vault::search(const QString &query, const QString &date) {
    m_query = query; m_date = date;
    m_notes.clear();
    if (!m_db.isOpen()) { emit notesChanged(); return; }
    QString sql = "SELECT path,title,date,modified FROM notes WHERE 1=1";
    QStringList terms;
    for (QString term : query.simplified().split(' ', Qt::SkipEmptyParts)) {
        term.replace('"', "\"\""); terms << "\"" + term + "\"*";
    }
    if (!terms.isEmpty()) sql += " AND notes MATCH ?";
    if (!date.isEmpty()) sql += " AND date=?";
    sql += " ORDER BY CAST(modified AS INTEGER) DESC, path LIMIT 300";
    QSqlQuery q(m_db); q.prepare(sql);
    if (!terms.isEmpty()) q.addBindValue(terms.join(" AND "));
    if (!date.isEmpty()) q.addBindValue(date);
    if (!q.exec()) report("Search failed: " + q.lastError().text());
    while (q.next()) {
        const QString path = q.value(0).toString();
        m_notes << QVariantMap{{"url", QUrl::fromLocalFile(m_path + "/" + path)},
            {"title", q.value(1)}, {"date", q.value(2)}, {"modified", q.value(3)}};
    }
    emit notesChanged();
}

QStringList Vault::noteDates() const {
    QStringList dates;
    if (!m_db.isOpen()) return dates;
    QSqlQuery q(m_db); q.exec("SELECT DISTINCT date FROM notes WHERE date<>'' ORDER BY date");
    while (q.next()) dates << q.value(0).toString();
    return dates;
}
