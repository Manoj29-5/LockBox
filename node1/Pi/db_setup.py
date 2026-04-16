import sqlite3

conn = sqlite3.connect("lockbox.db")
cursor = conn.cursor()

cursor.execute('''
    CREATE TABLE IF NOT EXISTS users (
        id       TEXT PRIMARY KEY,
        name     TEXT NOT NULL,
        email    TEXT NOT NULL,
        rfidcode TEXT,
        pinhash  TEXT
    )
''')

cursor.execute('''
    CREATE TABLE IF NOT EXISTS accesslog (
        id        INTEGER PRIMARY KEY AUTOINCREMENT,
        timestamp TEXT DEFAULT (datetime('now')),
        userid    TEXT,
        method    TEXT,
        success   INTEGER,
        photopath TEXT,
        FOREIGN KEY (userid) REFERENCES users(id)
    )
''')

cursor.execute('''
    CREATE TABLE IF NOT EXISTS qrcodes (
        id        INTEGER PRIMARY KEY AUTOINCREMENT,
        codehash  TEXT NOT NULL,
        userid    TEXT,
        starttime TEXT,
        exptime   TEXT,
        used      INTEGER DEFAULT 0,
        FOREIGN KEY (userid) REFERENCES users(id)
    )
''')

conn.commit()
conn.close()
print("Database and tables created successfully.")
