import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/theme.dart';
import '../model/inventory.dart';
import '../viewmodel/inventory_viewmodel.dart';

class Block extends StatelessWidget {
  const Block(this.child, {super.key, this.padding = 16});
  final Widget child;
  final double padding;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(
      color: surface,
      borderRadius: radius(19),
      border: Border.all(color: const Color(0xff2c3030)),
    ),
    padding: EdgeInsets.all(padding),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class Picture extends StatelessWidget {
  const Picture(this.item, {super.key, this.size = 58});
  final Item item;
  final double size;
  @override
  Widget build(BuildContext context) {
    final index = const ['두부', '샐러드', '우유', '주방 세제'].indexOf(item.name);
    return ClipRRect(
      borderRadius: radius(14),
      child: SizedBox.square(
        dimension: size,
        child: index < 0
            ? ColoredBox(
                color: active,
                child: Icon(
                  item.category == '식품'
                      ? Icons.kitchen_outlined
                      : Icons.inventory_2_outlined,
                  size: size * .5,
                  color: lime,
                ),
              )
            : Image.asset('assets/product$index.webp', fit: BoxFit.cover),
      ),
    );
  }
}

class DueBadge extends StatelessWidget {
  const DueBadge(this.days, {super.key});
  final int days;
  @override
  Widget build(BuildContext context) {
    final color = days > 7 ? muted : statusColors[bucket(days)];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: radius(8),
      ),
      child: Text(deadline(days), style: label(12, color, FontWeight.w700)),
    );
  }
}

class Options extends StatelessWidget {
  const Options(this.options, this.selected, this.onSelect, {super.key});
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelect;
  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 6,
      children: [
        for (final opt in options)
          Expanded(
            child: Semantics(
              selected: selected == opt,
              button: true,
              child: InkWell(
                borderRadius: radius(25),
                onTap: () => onSelect(opt),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Container(
                    alignment: Alignment.center,
                    constraints: const BoxConstraints(minHeight: 36),
                    decoration: BoxDecoration(
                      color: selected == opt ? active : surface,
                      border: Border.all(
                        color: selected == opt ? active : line,
                      ),
                      borderRadius: radius(25),
                    ),
                    child: Text(
                      opt,
                      textAlign: TextAlign.center,
                      style: label(
                        14,
                        selected == opt ? ink : muted,
                        selected == opt ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class Soft extends StatelessWidget {
  const Soft(this.text, this.press, {super.key, this.danger = false});
  final String text;
  final VoidCallback? press;
  final bool danger;
  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      backgroundColor: line,
      foregroundColor: danger ? coral : ink,
    ),
    onPressed: press,
    child: Text(text, textAlign: TextAlign.center),
  );
}

class Counter extends StatelessWidget {
  const Counter(this.ctrl, {super.key, this.max = 9999});
  final TextEditingController ctrl;
  final int max;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: ctrl,
    builder: (context, v, _) {
      final n = int.tryParse(v.text) ?? 0;
      return Row(
        children: [
          IconButton(
            tooltip: '줄이기',
            onPressed: n > 1 ? () => ctrl.text = '${n - 1}' : null,
            icon: const Icon(Icons.remove),
          ),
          Expanded(
            child: TextField(
              controller: ctrl,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              decoration: const InputDecoration(
                contentPadding: EdgeInsets.symmetric(
                  vertical: 13,
                  horizontal: 2,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: '늘리기',
            onPressed: n < max ? () => ctrl.text = '${n + 1}' : null,
            icon: const Icon(Icons.add),
          ),
        ],
      );
    },
  );
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String body, {
  bool danger = true,
  String? action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소'),
          ),
          FilledButton(
            style: danger
                ? FilledButton.styleFrom(
                    backgroundColor: coral,
                    foregroundColor: bg,
                  )
                : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action ?? title),
          ),
        ],
      ),
    ) ??
    false;

void toast(BuildContext context, String message, {VoidCallback? undo}) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 5),
        persist: false,
        action: undo == null
            ? null
            : SnackBarAction(label: '되돌리기', onPressed: undo),
      ),
    );
}

Future<bool> process(
  BuildContext context,
  InventoryViewModel vm,
  Item item,
  int n,
  bool discard,
) async {
  final result = await vm.record(item, n, discard);
  if (!context.mounted) return false;
  if (result == null) {
    toast(context, '처리하지 못했어요. 남은 수량을 확인해 주세요.');
    return false;
  }
  final messenger = ScaffoldMessenger.of(context);
  toast(
    context,
    '${item.name} $n${item.unit} ${result.action}했어요.',
    undo: () async {
      final ok = await vm.undo(result.id);
      if (messenger.mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text(ok ? '수량을 복원했어요.' : '복원하지 못했어요.')),
        );
      }
    },
  );
  return true;
}
