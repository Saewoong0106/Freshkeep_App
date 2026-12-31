import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:uuid/uuid.dart';
import '../model/inventory.dart';
import '../service/reminders.dart';
import '../data/repository.dart';

final inventoryProvider = ChangeNotifierProvider<InventoryViewModel>(
  (ref) => InventoryViewModel(SqliteRepository(), Reminders())..load(),
);

class InventoryViewModel extends ChangeNotifier {
  InventoryViewModel(this.store, this.bridge, {this.clock = DateTime.now});
  final InventoryRepository store;
  final Reminders bridge;
  final DateTime Function() clock;
  Inventory state = const Inventory();
  String permission = '미결정';
  bool loading = true, loadFailed = false, busy = false, syncFailed = false;
  bool _disposed = false;
  ReminderPlan scheduled = const ReminderPlan([], 0);
  Timer? _midnight;
  Future<void> _syncQueue = Future.value();
  @override
  void dispose() {
    _disposed = true;
    _midnight?.cancel();
    super.dispose();
  }

  void _update() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    if (busy) return;
    loading = true;
    _update();
    await _read();
  }

  Future<void> _read({bool waitForSync = true}) async {
    try {
      state = await store.load();
      loadFailed = false;
    } catch (_) {
      loadFailed = true;
    }
    loading = false;
    if (_disposed) return;
    _update();
    if (!loadFailed) {
      final task = refresh();
      if (waitForSync) await task;
    }
  }

  Future<void> refresh({bool ask = false}) {
    if (_disposed || loading || loadFailed) return Future.value();
    final now = clock();
    _midnight?.cancel();
    _midnight = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now) +
          const Duration(seconds: 1),
      refresh,
    );
    _update();
    // Serialize OS requests so an older schedule can never overwrite a newer one.
    return _syncQueue = _syncQueue.then((_) async {
      if (_disposed) return;
      try {
        permission = await bridge.permission(ask: ask);
        final next = plan(state, clock());
        final allowed = permission == '허용됨';
        await bridge.sync(allowed ? next.jobs : []);
        scheduled = allowed ? next : const ReminderPlan([], 0);
        syncFailed = false;
      } catch (_) {
        syncFailed = true;
      }
      _update();
    });
  }

  Future<bool> _write(Future<void> Function() op) async {
    if (busy || loadFailed) return false;
    busy = true;
    _update();
    try {
      await op();
      // A committed operation must not be repeated if a subsequent read fails.
      await _read(waitForSync: false);
      // Wait for the new snapshot, not an OS permission dialog.
      return true;
    } catch (_) {
      return false;
    } finally {
      busy = false;
      _update();
    }
  }

  Future<bool> save(Item item, bool edit) =>
      _write(() => store.save(item, edit));
  Future<Entry?> record(Item item, int n, bool discarded) async {
    if (n <= 0 || n > (state.find(item.id)?.remaining ?? 0)) return null;
    final entry = Entry(const Uuid().v4(), item.id, discarded, n, clock());
    return await _write(() => store.record(entry)) ? entry : null;
  }

  Future<bool> undo(String id) => _write(() => store.undo(id, clock()));
  Future<bool> remove(String id) => _write(() => store.remove(id));
  Future<bool> reset() => _write(store.reset);
  Future<bool> configure(Preferences prefs) async {
    final now = clock(), old = state.prefs;
    if (old.minute != prefs.minute &&
        now.hour * 60 + now.minute >= old.minute) {
      prefs = prefs.change(skip: dateKey(now));
    }
    return _write(() => store.configure(prefs));
  }
}
