import 'package:flutter/services.dart';
import '../model/inventory.dart';

class ReminderPlan {
  final List<RowData> jobs;
  final int waiting;
  const ReminderPlan(this.jobs, this.waiting);
}

// Compare calendar dates in UTC, but construct each delivery at local wall time.
ReminderPlan plan(Inventory state, DateTime now) {
  final p = state.prefs;
  final groups = <int, List<String>>{};
  if (p.enabled) {
    for (final item in state.stock) {
      if (daysLeft(item.activeFrom, item.due) < 0) continue;
      for (final offset in [if (p.seven) -7, if (p.one) -1, p.onDay ? 0 : 1]) {
        final d = calendarDay(item.due, offset);
        final local = DateTime(
          d.year,
          d.month,
          d.day,
          p.time.hour,
          p.time.minute,
        );
        if (!local.isAfter(now) || dateKey(local) == p.skip) continue;
        final label = switch (offset) {
          -7 => '7일 남음',
          -1 => '내일까지',
          0 => '오늘까지',
          _ => '1일 지남',
        };
        (groups[local.millisecondsSinceEpoch] ??= []).add(
          '${item.name} ${item.remaining}${item.unit} · $label',
        );
      }
    }
  }
  final times = groups.keys.toList()..sort();
  final jobs = <RowData>[];
  for (final ms in times.take(60)) {
    final rows = groups[ms]!;
    jobs.add({
      'id': int.parse(
        dateKey(DateTime.fromMillisecondsSinceEpoch(ms)).replaceAll('-', ''),
      ),
      'at': ms,
      'title': 'FreshKeep · 확인할 품목 ${rows.length}건',
      'body':
          rows.take(2).join(' / ') +
          (rows.length > 2 ? ' 외 ${rows.length - 2}건' : ''),
    });
  }
  return ReminderPlan(jobs, times.length - jobs.length);
}

class Reminders {
  static const _channel = MethodChannel('freshkeep/reminders');
  Future<String> permission({bool ask = false}) async =>
      await _channel.invokeMethod<String>(ask ? 'request' : 'permission') ??
      '미결정';
  Future<void> sync(List<RowData> jobs) =>
      _channel.invokeMethod<void>('schedule', jobs);
  Future<void> settings() => _channel.invokeMethod<void>('settings');
  Future<void> test() => _channel.invokeMethod<void>('test');
}
