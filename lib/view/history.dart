import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme.dart';
import '../model/inventory.dart';
import '../viewmodel/inventory_viewmodel.dart';
import 'common.dart';
import 'detail.dart';

class HistoryView extends ConsumerStatefulWidget {
  const HistoryView({super.key});
  @override
  ConsumerState<HistoryView> createState() => _HistoryState();
}

class _HistoryState extends ConsumerState<HistoryView> {
  String filter = '전체';
  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(inventoryProvider);
    final history = vm.state.history
        .where((e) => filter == '전체' || filter == e.action)
        .toList();
    final items = {for (final p in vm.state.items) p.id: p};
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            Options(
              const ['전체', '사용', '폐기'],
              filter,
              (v) => setState(() => filter = v),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: history.isEmpty
                  ? const Center(child: Text('아직 이력이 없어요.'))
                  : ListView.builder(
                      itemCount: history.length,
                      itemBuilder: (context, i) {
                        final e = history[i], t = e.time, p = items[e.itemId]!;
                        return Block(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 8,
                            children: [
                              InkWell(
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => DetailView(id: p.id),
                                  ),
                                ),
                                child: Row(
                                  spacing: 12,
                                  children: [
                                    Picture(p, size: 48),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${p.name} · ${e.qty}${p.unit} ${e.action}',
                                            style: label(
                                              17,
                                              e.discarded ? coral : ink,
                                            ),
                                          ),
                                          Text(
                                            '기한 ${pretty(p.due, vm.clock())}',
                                            style: label(14, muted),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      Icons.chevron_right,
                                      color: muted,
                                    ),
                                  ],
                                ),
                              ),
                              Wrap(
                                spacing: 12,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    '${dateKey(t)}  ${pad(t.hour)}:${pad(t.minute)}',
                                    style: label(13, muted),
                                  ),
                                  Soft(
                                    '${e.action} 취소',
                                    vm.busy
                                        ? null
                                        : () async {
                                            final ok = await vm.undo(e.id);
                                            if (mounted) {
                                              toast(
                                                this.context,
                                                ok
                                                    ? '수량을 복원했어요.'
                                                    : '복원하지 못했어요.',
                                              );
                                            }
                                          },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
