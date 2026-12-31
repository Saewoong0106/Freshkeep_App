import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import '../model/inventory.dart';

abstract interface class InventoryRepository {
  Future<Inventory> load();
  Future<void> save(Item item, bool edit);
  Future<void> record(Entry event);
  Future<void> undo(String eventId, DateTime today);
  Future<void> remove(String id);
  Future<void> configure(Preferences prefs);
  Future<void> reset();
}

// Each block is a complete SQL statement, including trigger bodies.
const schema = [
  '''CREATE TABLE inventory_items (
id TEXT PRIMARY KEY NOT NULL, name TEXT NOT NULL CHECK(length(trim(name)) BETWEEN 1 AND 60),
category TEXT NOT NULL CHECK(category IN ('식품','생활용품')),
location TEXT NOT NULL CHECK(location IN ('냉장','냉동','실온','기타')),
initial_qty INTEGER NOT NULL CHECK(typeof(initial_qty)='integer' AND initial_qty BETWEEN 1 AND 9999),
unit TEXT NOT NULL CHECK(length(trim(unit)) BETWEEN 1 AND 10),
expiry_date TEXT NOT NULL, active_from TEXT NOT NULL, memo TEXT NOT NULL,
created_at TEXT NOT NULL, updated_at TEXT NOT NULL)''',
  '''CREATE TABLE inventory_events (
id TEXT PRIMARY KEY NOT NULL,item_id TEXT NOT NULL REFERENCES inventory_items(id) ON DELETE CASCADE,
action TEXT NOT NULL CHECK(action IN ('USED','DISCARDED')),
qty INTEGER NOT NULL CHECK(typeof(qty)='integer' AND qty>0),occurred_at TEXT NOT NULL)''',
  '''CREATE INDEX events_by_item ON inventory_events(item_id)''',
  '''CREATE VIEW inventory_balance AS
SELECT i.*, i.initial_qty - COALESCE((SELECT SUM(e.qty) FROM inventory_events e WHERE e.item_id=i.id),0) AS remaining
FROM inventory_items i''',
  '''CREATE TRIGGER guard_quantity BEFORE INSERT ON inventory_events
WHEN NEW.qty > (SELECT remaining FROM inventory_balance WHERE id=NEW.item_id)
BEGIN SELECT RAISE(ABORT,'INSUFFICIENT_STOCK'); END''',
  '''CREATE TRIGGER guard_edit BEFORE UPDATE OF initial_qty,unit ON inventory_items
WHEN NEW.initial_qty < (SELECT COALESCE(SUM(qty),0) FROM inventory_events WHERE item_id=OLD.id)
OR (NEW.unit <> OLD.unit AND EXISTS(SELECT 1 FROM inventory_events WHERE item_id=OLD.id))
BEGIN SELECT RAISE(ABORT,'INVALID_EDIT'); END''',
  '''CREATE TABLE app_settings (id INTEGER PRIMARY KEY CHECK(id=1),
enabled INTEGER NOT NULL DEFAULT 0,d7 INTEGER NOT NULL DEFAULT 1,d1 INTEGER NOT NULL DEFAULT 1,
final_offset INTEGER NOT NULL DEFAULT 1, notify_minute INTEGER NOT NULL DEFAULT 540 CHECK(notify_minute BETWEEN 0 AND 1439),
skip_date TEXT NOT NULL DEFAULT '')''',
  '''INSERT INTO app_settings(id) VALUES(1)''',
];

class SqliteRepository implements InventoryRepository {
  Database? _connection;
  Future<Database> get _db async => _connection ??= await openDatabase(
    path.join(await getDatabasesPath(), 'freshkeep.db'),
    version: 1,
    onConfigure: (db) => db.execute('PRAGMA foreign_keys=ON'),
    onCreate: (db, version) async {
      for (final sql in schema) {
        await db.execute(sql);
      }
    },
  );
  @override
  Future<Inventory> load() async => (await _db).transaction(
    (tx) async => Inventory(
      items: (await tx.query(
        'inventory_balance',
        orderBy: 'created_at DESC, id',
      )).map(Item.fromRow).toList(),
      history: (await tx.query(
        'inventory_events',
        orderBy: 'occurred_at DESC, rowid DESC',
      )).map(Entry.fromRow).toList(),
      prefs: Preferences.fromRow((await tx.query('app_settings')).single),
    ),
  );
  @override
  Future<void> save(Item item, bool edit) async {
    final db = await _db;
    final now = DateTime.now().toUtc().toIso8601String();
    final values = item.toRow()..['updated_at'] = now;
    if (edit) {
      final n = await db.update(
        'inventory_items',
        values,
        where: 'id=?',
        whereArgs: [item.id],
      );
      if (n != 1) throw StateError('Missing item');
    } else {
      await db.insert('inventory_items', values..['created_at'] = now);
    }
  }

  @override
  Future<void> record(Entry event) async {
    await (await _db).transaction((tx) async {
      await tx.insert('inventory_events', event.toRow());
      await tx.update(
        'inventory_items',
        {'updated_at': event.time.toUtc().toIso8601String()},
        where: 'id=?',
        whereArgs: [event.itemId],
      );
    });
  }

  @override
  Future<void> undo(String eventId, DateTime today) async {
    await (await _db).transaction((tx) async {
      final rows = await tx.rawQuery(
        'SELECT b.id,b.remaining FROM inventory_balance b JOIN inventory_events e ON b.id=e.item_id WHERE e.id=?',
        [eventId],
      );
      if (rows.isEmpty) return;
      await tx.delete('inventory_events', where: 'id=?', whereArgs: [eventId]);
      await tx.update(
        'inventory_items',
        {
          'updated_at': today.toUtc().toIso8601String(),
          if (rows.single['remaining'] == 0) 'active_from': dateKey(today),
        },
        where: 'id=?',
        whereArgs: [rows.single['id']],
      );
    });
  }

  @override
  Future<void> remove(String id) async {
    await (await _db).delete('inventory_items', where: 'id=?', whereArgs: [id]);
  }

  @override
  Future<void> configure(Preferences prefs) async {
    await (await _db).update('app_settings', prefs.toRow(), where: 'id=1');
  }

  @override
  Future<void> reset() async {
    await (await _db).transaction((tx) async {
      await tx.delete('inventory_items');
      await tx.update(
        'app_settings',
        const Preferences().toRow(),
        where: 'id=1',
      );
    });
  }
}
