"""Run the app's SQLite DDL against a temporary stock file (Python 3)."""
import re
import sqlite3
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
source = (ROOT / 'lib/data/repository.dart').read_text(encoding='utf-8')
schema = re.findall(r"'''(.*?)'''", source.split('class SqliteRepository')[0], re.S)


def connect(path):
    db = sqlite3.connect(path)
    db.execute('PRAGMA foreign_keys = ON')
    return db


def stock(db):
    return db.execute('SELECT id,remaining FROM inventory_balance ORDER BY id').fetchall()


def reject(db, statement):
    try:
        db.execute(statement)
    except sqlite3.IntegrityError:
        return
    raise AssertionError(f'Expected constraint failure for {statement}')


with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp) / 'freshkeep.db'
    conn = connect(path)
    with conn:
        for sql in schema:
            conn.execute(sql)
        for key, qty, day in [('A', 3, '2027-01-13'), ('B', 1, '2027-01-20')]:
            conn.execute("""INSERT INTO inventory_items
                (id,name,category,location,initial_qty,unit,expiry_date,active_from,memo,created_at,updated_at)
                VALUES (?, '우유', '식품', '냉장', ?, '팩', ?, '2027-01-10', '', 't', 't')""",
                (key, qty, day))
        conn.execute("INSERT INTO inventory_events VALUES('1','A','USED',1,'t')")
    conn.close()

    conn = connect(path)
    with conn:
        assert stock(conn) == [('A', 2), ('B', 1)]
        conn.execute("INSERT INTO inventory_events VALUES('2','A','DISCARDED',2,'t')")
        assert stock(conn) == [('A', 0), ('B', 1)]
        reject(conn, "INSERT INTO inventory_events VALUES('3','A','USED',1,'t')")
        reject(conn, "UPDATE inventory_items SET initial_qty=2 WHERE id='A'")
        reject(conn, "UPDATE inventory_items SET unit='병' WHERE id='A'")
        reject(conn, "INSERT INTO inventory_events VALUES('3','C','USED',1,'t')")
        reject(conn, "INSERT INTO inventory_events VALUES('3','B','USED',0.5,'t')")
        reject(conn, "INSERT INTO inventory_events VALUES('1','B','USED',1,'t')")
        for changes in (1, 0):
            assert conn.execute("DELETE FROM inventory_events WHERE id='2'").rowcount == changes
        assert stock(conn) == [('A', 2), ('B', 1)]
        conn.execute("DELETE FROM inventory_items WHERE id='A'")
        assert stock(conn) == [('B', 1)]
        assert conn.execute('SELECT COUNT(*) FROM inventory_events').fetchone() == (0,)
        assert not conn.execute('PRAGMA foreign_key_check').fetchall()
        assert conn.execute('SELECT enabled, notify_minute FROM app_settings').fetchone() == (0, 540)
    conn.close()
print('SQLite schema, reopen, quantity guards, undo, cascade and settings OK')
