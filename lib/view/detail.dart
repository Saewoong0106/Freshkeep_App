import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme.dart';
import '../model/inventory.dart';
import '../viewmodel/inventory_viewmodel.dart';
import 'common.dart';
import 'item_form.dart';

class DetailView extends ConsumerWidget {
  const DetailView({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vm = ref.watch(inventoryProvider);
    final p = vm.state.find(id);
    if (p == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('삭제된 품목이에요.')),
      );
    }
    Future<void> change(bool discard, {bool quick = false}) async {
      final n = quick
          ? 1
          : await showModalBottomSheet<int>(
              context: context,
              isScrollControlled: true,
              builder: (_) => QuantitySheet(p, discard),
            );
      if (n == null || !context.mounted) return;
      if (discard &&
          (!await confirm(
                context,
                '폐기 확인',
                '${p.name} $n${p.unit}을 폐기한 것으로 기록할까요?',
              ) ||
              !context.mounted)) {
        return;
      }
      final ok = await process(context, vm, p, n, discard);
      if (context.mounted && ok && n == p.remaining) Navigator.pop(context);
    }

    Future<void> form(bool copy) async {
      final saved = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => ItemForm(item: p, copy: copy),
        ),
      );
      if (context.mounted && saved == true) {
        Navigator.pop(context, true);
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('품목 상세'),
        actions: [
          PopupMenuButton<String>(
            tooltip: '메뉴',
            onSelected: (_) async {
              final count = vm.state.history
                  .where((e) => e.itemId == id)
                  .length;
              if (!await confirm(
                    context,
                    '영구 삭제',
                    '${p.name} 품목과 연결된 이력 $count건이 모두 삭제돼요. 되돌릴 수 없어요.',
                  ) ||
                  !context.mounted) {
                return;
              }
              final ok = await vm.remove(id);
              if (context.mounted) {
                toast(context, ok ? '삭제했어요.' : '삭제하지 못했어요.');
                if (ok) Navigator.pop(context);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'delete',
                child: Text('영구 삭제', style: TextStyle(color: coral)),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Block(
              Column(
                spacing: 12,
                children: [
                  Picture(p, size: 112),
                  Text(p.name, style: label(26), textAlign: TextAlign.center),
                  DueBadge(daysLeft(vm.clock(), p.due)),
                  Text(
                    '${p.category} · ${p.location} · ${pretty(p.due, vm.clock())}',
                    style: label(15, muted),
                  ),
                  Text('남은 수량 ${p.remaining}${p.unit}', style: label(20)),
                  if (p.memo.isNotEmpty) Text(p.memo),
                ],
              ),
            ),
            if (p.remaining > 0) ...[
              FilledButton(
                onPressed: vm.busy ? null : () => change(false, quick: true),
                child: Text('1${p.unit} 사용'),
              ),
              const SizedBox(height: 10),
              Soft('여러 개 사용', () => change(false)),
              const SizedBox(height: 10),
              Soft('폐기', () => change(true), danger: true),
              const SizedBox(height: 10),
            ],
            Row(
              spacing: 10,
              children: [
                Expanded(child: Soft('수정', () => form(false))),
                Expanded(child: Soft('다시 등록', () => form(true))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class QuantitySheet extends StatefulWidget {
  const QuantitySheet(this.item, this.discard, {super.key});
  final Item item;
  final bool discard;
  @override
  State<QuantitySheet> createState() => _QuantitySheetState();
}

class _QuantitySheetState extends State<QuantitySheet> {
  final ctrl = TextEditingController(text: '1');
  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.item;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          spacing: 14,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.discard ? '폐기' : '여러 개 사용', style: label(22)),
            Text('${p.name} · 남은 수량 ${p.remaining}${p.unit}'),
            Counter(ctrl, max: p.remaining),
            ValueListenableBuilder(
              valueListenable: ctrl,
              builder: (context, value, _) {
                final n = int.tryParse(value.text) ?? 0;
                return FilledButton(
                  onPressed: n > 0 && n <= p.remaining
                      ? () => Navigator.pop(context, n)
                      : null,
                  child: const Text('확인'),
                );
              },
            ),
            Soft('취소', () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}
