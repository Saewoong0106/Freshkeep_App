import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../model/inventory.dart';
import '../core/theme.dart';
import '../viewmodel/inventory_viewmodel.dart';
import 'common.dart';

class ItemForm extends ConsumerStatefulWidget {
  const ItemForm({super.key, this.item, this.copy = false});
  final Item? item;
  final bool copy;
  @override
  ConsumerState<ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends ConsumerState<ItemForm> {
  final name = TextEditingController(),
      unit = TextEditingController(text: '개'),
      memo = TextEditingController(),
      qty = TextEditingController(text: '1');
  String category = '식품', loc = '냉장', error = '';
  DateTime? due;
  bool touched = false, saved = false;
  Item? get original => widget.copy ? null : widget.item;
  @override
  void initState() {
    super.initState();
    final p = widget.item;
    if (p != null) {
      fill(p);
      if (!widget.copy) {
        qty.text = p.initial.toString();
        due = p.due;
        memo.text = p.memo;
      }
    }
  }

  void fill(Item p) {
    name.text = p.name;
    unit.text = p.unit;
    category = p.category;
    loc = p.location;
    qty.text = '1';
    due = null;
    memo.clear();
    touched = true;
    error = '';
  }

  @override
  void dispose() {
    scroll.dispose();
    for (final c in [name, unit, memo, qty]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save(bool more) async {
    final vm = ref.read(inventoryProvider);
    final date = due,
        n = int.tryParse(qty.text),
        p = original,
        used = p?.used ?? 0;
    final title = name.text.trim(), measure = unit.text.trim();
    final today = vm.clock();
    if (title.isEmpty ||
        measure.isEmpty ||
        n == null ||
        n < 1 ||
        n > 9999 ||
        date == null) {
      setState(() => error = '이름, 기한, 수량(1~9,999), 단위를 확인해 주세요.');
      return;
    }
    if (n < used) {
      setState(() => error = '이미 처리한 수량($used)보다 작게 정정할 수 없어요.');
      return;
    }
    if (daysLeft(today, date) < 0 &&
        (p == null || dateKey(p.due) != dateKey(date))) {
      if (!await confirm(
            context,
            '기한이 지났어요',
            '기록용으로 등록할까요? 지난 기한은 알림을 보내지 않아요.',
            danger: false,
            action: '저장',
          ) ||
          !mounted) {
        return;
      }
    }
    if (p == null &&
        vm.state.stock.any(
          (i) =>
              i.name == title &&
              i.unit == measure &&
              i.location == loc &&
              dateKey(i.due) == dateKey(date),
        )) {
      if (!await confirm(
            context,
            '같은 품목이 있어요',
            '기한과 위치가 같은 $title 품목을 별도로 등록할까요?',
            danger: false,
            action: '별도 등록',
          ) ||
          !mounted) {
        return;
      }
    }
    final reset =
        p == null || p.remaining == 0 || dateKey(p.due) != dateKey(date);
    final item = Item(
      id: p?.id ?? const Uuid().v4(),
      name: title,
      location: loc,
      category: category,
      unit: measure,
      memo: memo.text.trim(),
      initial: n,
      remaining: n - used,
      due: date,
      activeFrom: reset ? today : p.activeFrom,
    );
    final ok = await vm.save(item, p != null);
    if (!mounted) return;
    if (!ok) {
      setState(() => error = '저장하지 못했어요. 입력값을 확인하고 다시 시도해 주세요.');
      return;
    }
    saved = true;
    if (!more) {
      Navigator.pop(context, true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      name.clear();
      unit.text = '개';
      memo.clear();
      qty.text = '1';
      due = null;
      error = '';
    });
    if (scroll.hasClients) scroll.jumpTo(0);
    toast(context, '저장했어요. 다음 품목을 입력해 주세요.');
  }

  final scroll = ScrollController();
  Widget heading(String title) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(title, style: label(15)),
  );
  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(inventoryProvider), p = original;
    final today = vm.clock();
    final recent = vm.state
        .recent(name.text)
        .where((i) => i.name != name.text)
        .toList();
    final locked = (p?.used ?? 0) > 0;
    return Scaffold(
      appBar: AppBar(
        title: Text(p == null ? '품목 등록' : '품목 수정'),
        leading: BackButton(onPressed: () => Navigator.pop(context, saved)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                controller: scroll,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
                children: [
                  if (p == null && name.text.isEmpty && recent.isNotEmpty) ...[
                    heading('최근 품목'),
                    suggestions(recent),
                  ],
                  heading('품목 이름'),
                  TextField(
                    controller: name,
                    onChanged: (_) => setState(() => error = ''),
                    maxLength: 60,
                    decoration: const InputDecoration(
                      hintText: '이름 검색 또는 직접 입력',
                      counterText: '',
                    ),
                  ),
                  if (p == null && name.text.isNotEmpty && recent.isNotEmpty)
                    suggestions(recent),
                  heading('분류'),
                  Options(
                    categories,
                    category,
                    (v) => setState(() {
                      category = v;
                      if (!touched) loc = v == '식품' ? '냉장' : '기타';
                    }),
                  ),
                  heading('보관 위치'),
                  Options(
                    locations,
                    loc,
                    (v) => setState(() {
                      loc = v;
                      touched = true;
                    }),
                  ),
                  heading('기한'),
                  InkWell(
                    onTap: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: due ?? today,
                        firstDate: DateTime(1900),
                        lastDate: DateTime(2200, 12, 31),
                        helpText: '기한 선택',
                      );
                      if (mounted && d != null) setState(() => due = d);
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        suffixIcon: Icon(Icons.calendar_month_outlined),
                      ),
                      child: Text(
                        due == null ? '날짜 선택' : dateKey(due!),
                        style: label(16, due == null ? muted : ink),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final (i, tag) in const [
                        '오늘',
                        '+3일',
                        '+1주',
                        '+1개월',
                        '+6개월',
                        '+1년',
                      ].indexed)
                        Soft(
                          tag,
                          () => setState(() {
                            due = i < 3
                                ? calendarDay(today, const [0, 3, 7][i])
                                : addMonths(today, const [1, 6, 12][i - 3]);
                            error = '';
                          }),
                        ),
                    ],
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: 14,
                    children: [
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            heading(locked ? '최초 수량' : '수량'),
                            Counter(qty),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            heading('단위'),
                            TextField(
                              controller: unit,
                              enabled: !locked,
                              maxLength: 10,
                              decoration: const InputDecoration(
                                counterText: '',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (locked)
                    Text(
                      '이미 처리한 수량은 ${p!.used}${p.unit}이에요. 단위는 유지되며 수정한 품목 정보는 이력에도 반영돼요.',
                      style: label(13, muted),
                    ),
                  heading('메모 (선택)'),
                  TextField(
                    controller: memo,
                    maxLength: 300,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      hintText: '개봉일이나 보관 방법을 기록해 보세요.',
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Column(
                children: [
                  if (error.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(error, style: label(14, coral)),
                    ),
                  Row(
                    spacing: 10,
                    children: [
                      if (p == null)
                        Expanded(
                          flex: 3,
                          child: Soft(
                            '저장 후 계속 등록',
                            vm.busy ? null : () => save(true),
                          ),
                        ),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: vm.busy ? null : () => save(false),
                          child: const Text('저장'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget suggestions(List<Item> items) => Wrap(
    spacing: 8,
    runSpacing: 6,
    children: [
      for (final i in items) Soft(i.name, () => setState(() => fill(i))),
    ],
  );
}
