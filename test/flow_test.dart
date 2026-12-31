import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freshkeep/main.dart';
import 'package:freshkeep/data/repository.dart';
import 'package:freshkeep/model/inventory.dart';
import 'package:freshkeep/service/reminders.dart';
import 'package:freshkeep/viewmodel/inventory_viewmodel.dart';
import 'package:freshkeep/view/home.dart';

final sampleDay = DateTime(2027, 1, 10, 10);
final samples = [
  for (final (name, qty, unit, days) in [
    ('우유', 3, '팩', 3),
    ('두부', 1, '모', -1),
    ('샐러드', 1, '팩', 0),
    ('주방 세제', 1, '병', 31),
  ])
    Item(
      id: name,
      name: name,
      initial: qty,
      remaining: qty,
      unit: unit,
      activeFrom: sampleDay,
      due: calendarDay(sampleDay, days),
      location: name == '주방 세제' ? '기타' : '냉장',
      category: name == '주방 세제' ? '생활용품' : '식품',
    ),
];

class TestStore implements InventoryRepository {
  final stock = <String, Item>{};
  final events = <Entry>[];
  Preferences prefs = const Preferences();
  TestStore([bool seed = true]) {
    if (seed) {
      for (final p in samples) {
        stock[p.id] = p;
      }
    }
  }
  @override
  Future<Inventory> load() async => Inventory(
    items: [
      for (final i in stock.values)
        Item.fromRow({
          ...i.toRow(),
          'remaining':
              i.initial -
              events
                  .where((e) => e.itemId == i.id)
                  .fold<int>(0, (a, e) => a + e.qty),
        }),
    ],
    history: events.reversed.toList(),
    prefs: prefs,
  );
  @override
  Future<void> save(Item item, bool edit) async {
    stock[item.id] = item;
  }

  @override
  Future<void> record(Entry event) async {
    events.add(event);
  }

  @override
  Future<void> undo(String eventId, DateTime today) async {
    events.removeWhere((e) => e.id == eventId);
  }

  @override
  Future<void> remove(String id) async {
    stock.remove(id);
    events.removeWhere((e) => e.itemId == id);
  }

  @override
  Future<void> configure(Preferences prefs) async {
    this.prefs = prefs;
  }

  @override
  Future<void> reset() async {
    events.clear();
    stock.clear();
    prefs = const Preferences();
  }
}

class TestNotifications extends Reminders {
  bool fail = false;
  @override
  Future<String> permission({bool ask = false}) async => '허용됨';
  @override
  Future<void> sync(List<RowData> jobs) async {
    if (fail) throw StateError('failure');
  }
}

Future<InventoryViewModel> start(
  WidgetTester tester, {
  bool seed = true,
  double width = 390,
}) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final vm = InventoryViewModel(
    TestStore(seed),
    TestNotifications(),
    clock: () => sampleDay,
  );
  await vm.load();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [inventoryProvider.overrideWith((ref) => vm)],
      child: const FreshKeep(),
    ),
  );
  await tester.pumpAndSettle();
  return vm;
}

Future<void> tap(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('우유 두 묶음 등록, 부분 사용, 폐기와 취소', (t) async {
    final vm = await start(t);
    await tap(t, find.text('품목 등록'));
    await tap(t, find.text('우유'));
    await tap(t, find.text('날짜 선택'));
    await tap(t, find.text('20'));
    await tap(t, find.text('확인'));
    await tap(t, find.text('저장'));
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    expect(vm.state.stock.length, 5);
    final a = find.byWidgetPredicate((w) => w is StockRow && w.item.id == '우유');
    await tap(t, find.descendant(of: a, matching: find.text('1팩 사용')));
    expect(vm.state.find('우유')!.remaining, 2);
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    await tap(t, find.descendant(of: a, matching: find.text('우유')));
    await tap(t, find.text('폐기'));
    await tap(t, find.byTooltip('늘리기'));
    await tap(t, find.text('확인'));
    await tap(t, find.text('폐기 확인').last);
    expect(vm.state.find('우유')!.remaining, 0);
    await tap(t, find.text('이력'));
    await tap(t, find.text('폐기 취소'));
    expect(
      vm.state.stock.where((i) => i.name == '우유').map((i) => i.remaining),
      [2, 1],
    );
    expect(vm.state.history.single.action, '사용');
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('빈 화면과 등록 유효성 검사', (t) async {
    final vm = await start(t, seed: false, width: 340);
    await tap(t, find.text('첫 품목 등록'));
    await tap(t, find.text('저장'));
    expect(find.textContaining('확인해 주세요'), findsOneWidget);
    expect(vm.state.items, isEmpty);
    await t.enterText(find.byType(TextField).first, '계란');
    await tap(t, find.text('+3일'));
    await tap(t, find.text('저장'));
    expect(vm.state.items.single.name, '계란');
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('필터와 검색, 알림 예약 실패 후 복구', (t) async {
    final vm = await start(t, width: 360);
    await tap(t, find.text('냉동'));
    expect(find.text('검색 결과가 없어요.'), findsOneWidget);
    await tap(t, find.text('필터 초기화'));
    await tap(t, find.byTooltip('이름 검색'));
    await t.enterText(find.byType(TextField), '우유');
    await t.pumpAndSettle();
    expect(find.byType(StockRow), findsOneWidget);
    final bridge = vm.bridge as TestNotifications;
    bridge.fail = true;
    await vm.record(vm.state.find('우유')!, 1, false);
    await t.pumpAndSettle();
    expect(vm.syncFailed, true);
    bridge.fail = false;
    await vm.refresh();
    await t.pumpAndSettle();
    expect(vm.syncFailed, false);
    expect(vm.state.find('우유')!.remaining, 2);
    await tap(t, find.text('설정'));
    expect(find.text('테스트 알림'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
