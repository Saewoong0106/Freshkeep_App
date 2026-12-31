import 'package:flutter/material.dart' show TimeOfDay;

const locations = ['냉장', '냉동', '실온', '기타'];
const buckets = ['기한 지남', '오늘까지', '1~7일 남음', '여유'];
const categories = ['식품', '생활용품'];
String pad(int n) => n.toString().padLeft(2, '0');
String dateKey(DateTime d) => '${d.year}-${pad(d.month)}-${pad(d.day)}';
DateTime calendarDay(DateTime d, [int offset = 0]) =>
    DateTime.utc(d.year, d.month, d.day + offset);
DateTime addMonths(DateTime date, int months) {
  final last = DateTime.utc(date.year, date.month + months + 1, 0);
  return DateTime.utc(last.year, last.month, date.day.clamp(1, last.day));
}

int daysLeft(DateTime today, DateTime due) =>
    calendarDay(due).difference(calendarDay(today)).inDays;
int bucket(int days) => days < 0
    ? 0
    : days == 0
    ? 1
    : days <= 7
    ? 2
    : 3;
String deadline(int days) => days < 0
    ? '${-days}일 지남'
    : days == 0
    ? '오늘까지'
    : 'D-$days';
String pretty(DateTime d, DateTime today) =>
    "${today.year == d.year ? '' : '${d.year}년 '}${d.month}월 ${d.day}일";

typedef RowData = Map<String, Object?>;

class Item {
  final String id, name, location, category, unit, memo;
  final DateTime due, activeFrom;
  final int initial, remaining;
  const Item({
    required this.id,
    required this.name,
    required this.due,
    required this.activeFrom,
    required this.initial,
    required this.remaining,
    this.location = '냉장',
    this.category = '식품',
    this.unit = '개',
    this.memo = '',
  });
  int get used => initial - remaining;
  factory Item.fromRow(RowData r) => Item(
    id: r['id'] as String,
    name: r['name'] as String,
    location: r['location'] as String,
    category: r['category'] as String,
    unit: r['unit'] as String,
    memo: r['memo'] as String,
    due: DateTime.parse(r['expiry_date'] as String),
    activeFrom: DateTime.parse(r['active_from'] as String),
    initial: r['initial_qty'] as int,
    remaining: r['remaining'] as int,
  );
  RowData toRow() => {
    'id': id,
    'name': name,
    'location': location,
    'category': category,
    'unit': unit,
    'memo': memo,
    'expiry_date': dateKey(due),
    'active_from': dateKey(activeFrom),
    'initial_qty': initial,
  };
}

class Entry {
  final String id, itemId;
  final bool discarded;
  final int qty;
  final DateTime time;
  const Entry(this.id, this.itemId, this.discarded, this.qty, this.time);
  String get action => discarded ? '폐기' : '사용';
  factory Entry.fromRow(RowData r) => Entry(
    r['id'] as String,
    r['item_id'] as String,
    r['action'] == 'DISCARDED',
    r['qty'] as int,
    DateTime.parse(r['occurred_at'] as String).toLocal(),
  );
  RowData toRow() => {
    'id': id,
    'item_id': itemId,
    'action': discarded ? 'DISCARDED' : 'USED',
    'qty': qty,
    'occurred_at': time.toUtc().toIso8601String(),
  };
}

class Preferences {
  final bool enabled, seven, one, onDay;
  final int minute;
  final String skip;
  const Preferences({
    this.enabled = false,
    this.seven = true,
    this.one = true,
    this.onDay = false,
    this.minute = 540,
    this.skip = '',
  });
  TimeOfDay get time => TimeOfDay(hour: minute ~/ 60, minute: minute % 60);
  Preferences change({
    bool? enabled,
    bool? seven,
    bool? one,
    bool? onDay,
    int? minute,
    String? skip,
  }) => Preferences(
    enabled: enabled ?? this.enabled,
    seven: seven ?? this.seven,
    one: one ?? this.one,
    onDay: onDay ?? this.onDay,
    minute: minute ?? this.minute,
    skip: skip ?? this.skip,
  );
  factory Preferences.fromRow(RowData r) => Preferences(
    enabled: r['enabled'] == 1,
    seven: r['d7'] == 1,
    one: r['d1'] == 1,
    onDay: r['final_offset'] == 0,
    minute: r['notify_minute'] as int,
    skip: r['skip_date'] as String,
  );
  RowData toRow() => {
    'enabled': enabled ? 1 : 0,
    'd7': seven ? 1 : 0,
    'd1': one ? 1 : 0,
    'final_offset': onDay ? 0 : 1,
    'notify_minute': minute,
    'skip_date': skip,
  };
}

class Inventory {
  final List<Item> items;
  final List<Entry> history;
  final Preferences prefs;
  const Inventory({
    this.items = const [],
    this.history = const [],
    this.prefs = const Preferences(),
  });
  Item? find(String id) => items.where((i) => i.id == id).firstOrNull;
  Iterable<Item> get stock => items.where((i) => i.remaining > 0);
  List<Item> recent(String query) {
    final names = <String>{};
    return items
        .where(
          (i) =>
              i.name.toLowerCase().contains(query.trim().toLowerCase()) &&
              names.add(i.name),
        )
        .take(5)
        .toList();
  }
}
