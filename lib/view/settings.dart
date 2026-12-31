import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme.dart';
import '../model/inventory.dart';
import '../viewmodel/inventory_viewmodel.dart';
import 'common.dart';

class SettingsView extends ConsumerWidget {
  const SettingsView({super.key, required this.reset});
  final VoidCallback reset;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vm = ref.watch(inventoryProvider), p = vm.state.prefs;
    Future<void> change(Preferences prefs) async {
      if (!await vm.configure(prefs) && context.mounted) {
        toast(context, '설정을 저장하지 못했어요.');
      }
    }

    Future<void> permission() async {
      if (vm.permission == '미결정') {
        await vm.refresh(ask: true);
        return;
      }
      try {
        await vm.bridge.settings();
      } catch (_) {
        if (context.mounted) toast(context, '기기 설정에서 알림 권한을 확인해 주세요.');
      }
    }

    Widget toggle(String name, bool value, ValueChanged<bool> set) =>
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(name),
          value: value,
          onChanged: vm.busy ? null : set,
        );
    final jobs = vm.scheduled.jobs;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Block(
            Column(
              children: [
                toggle('알림 사용', p.enabled, (v) async {
                  await change(p.change(enabled: v));
                  if (v && context.mounted && vm.permission == '미결정') {
                    await vm.refresh(ask: true);
                  }
                }),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('기기 권한 · ${vm.permission}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: permission,
                ),
                if (vm.permission == '거부됨')
                  Text(
                    '기기 알림이 차단됐어요. 재고 관리는 계속 이용할 수 있어요.',
                    style: label(14, coral),
                  ),
                if (vm.syncFailed)
                  TextButton(
                    onPressed: vm.refresh,
                    child: const Text('알림 예약 실패 · 다시 시도'),
                  ),
              ],
            ),
          ),
          Block(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('알림 시간'),
                  trailing: Text(
                    p.time.format(context),
                    style: label(16, lime),
                  ),
                  onTap: () async {
                    final time = await showTimePicker(
                      context: context,
                      initialTime: p.time,
                    );
                    if (time != null && context.mounted) {
                      await change(
                        p.change(minute: time.hour * 60 + time.minute),
                      );
                    }
                  },
                ),
                toggle('D-7', p.seven, (v) => change(p.change(seven: v))),
                toggle('D-1', p.one, (v) => change(p.change(one: v))),
                Text('최종 알림', style: label(16)),
                const SizedBox(height: 8),
                Options(
                  const ['D+1', 'D-Day'],
                  p.onDay ? 'D-Day' : 'D+1',
                  (v) => change(p.change(onDay: v == 'D-Day')),
                ),
                const SizedBox(height: 14),
                Text(
                  jobs.isEmpty
                      ? '예약된 알림이 없어요.'
                      : '${jobs.length}일 예약 · ${dateKey(DateTime.fromMillisecondsSinceEpoch(jobs.last['at'] as int))}까지',
                  style: label(14, muted),
                ),
                if (vm.scheduled.waiting > 0)
                  Text('추가 ${vm.scheduled.waiting}일은 앱을 다시 열 때 순차 예약해요.'),
                if (p.skip == dateKey(vm.clock()))
                  const Text('변경한 시각은 내일부터 적용돼요.'),
              ],
            ),
          ),
          FilledButton(
            onPressed: () async {
              if (!p.enabled || vm.permission != '허용됨') {
                toast(context, '알림 사용과 기기 권한을 확인해 주세요.');
                return;
              }
              try {
                await vm.bridge.test();
                if (context.mounted) toast(context, '테스트 알림을 요청했어요.');
              } catch (_) {
                if (context.mounted) toast(context, '테스트 알림을 보내지 못했어요.');
              }
            },
            child: const Text('테스트 알림'),
          ),
          const SizedBox(height: 12),
          Soft('전체 초기화', () async {
            if (!await confirm(
                  context,
                  '전체 초기화',
                  '등록 품목 ${vm.state.items.length}건과 이력 ${vm.state.history.length}건, 알림 설정을 모두 지울까요? 되돌릴 수 없어요.',
                  action: '초기화',
                ) ||
                !context.mounted) {
              return;
            }
            final ok = await vm.reset();
            if (context.mounted) {
              toast(context, ok ? '초기화했어요.' : '초기화하지 못했어요.');
              if (ok) reset();
            }
          }, danger: true),
        ],
      ),
    );
  }
}
