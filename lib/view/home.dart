import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme.dart';
import '../model/inventory.dart';
import '../viewmodel/inventory_viewmodel.dart';
import 'common.dart';
import 'item_form.dart';
import 'detail.dart';
import 'history.dart';
import 'settings.dart';

class Dashboard extends ConsumerStatefulWidget {
  const Dashboard({super.key});
  @override
  ConsumerState<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends ConsumerState<Dashboard>
    with WidgetsBindingObserver {
  int tab = 0, group = -1;
  String location = '전체', query = '';
  bool searching = false, reverse = false;
  final scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(inventoryProvider).refresh();
    }
  }

  void clear() {
    setState(() {
      group = -1;
      location = '전체';
      query = '';
      reverse = false;
      searching = false;
      tab = 0;
    });
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  Future<void> add() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const ItemForm()),
    );
    if (saved == true && mounted) {
      clear();
      toast(context, '저장했어요.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(inventoryProvider);
    if (vm.loading || vm.loadFailed) {
      return Scaffold(
        body: Center(
          child: vm.loading
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('기기에서 재고를 불러오지 못했어요.'),
                    TextButton(onPressed: vm.load, child: const Text('다시 시도')),
                  ],
                ),
        ),
      );
    }
    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: tab == 0
          ? null
          : AppBar(
              title: Text(tab == 1 ? '이력' : '설정'),
              leading: BackButton(onPressed: () => setState(() => tab = 0)),
            ),
      body: switch (tab) {
        1 => const HistoryView(),
        2 => SettingsView(reset: clear),
        _ => home(vm),
      },
      floatingActionButton:
          tab == 0 && MediaQuery.viewInsetsOf(context).bottom == 0
          ? FloatingActionButton.extended(
              onPressed: add,
              backgroundColor: lime,
              foregroundColor: onLime,
              elevation: 3,
              shape: const StadiumBorder(),
              icon: const Icon(Icons.add),
              label: Text('품목 등록', style: label(16, onLime, FontWeight.w700)),
            )
          : null,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: surface,
          border: Border(top: BorderSide(color: line)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 10),
            child: Row(
              children: [
                for (int i = 0; i < 3; i++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: i == tab,
                      child: InkWell(
                        onTap: () {
                          FocusManager.instance.primaryFocus?.unfocus();
                          setState(() => tab = i);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 3,
                            children: [
                              Icon(
                                [
                                  Icons.home_outlined,
                                  Icons.history,
                                  Icons.settings_outlined,
                                ][i],
                                color: tab == i ? lime : muted,
                              ),
                              Text(
                                ['홈', '이력', '설정'][i],
                                style: label(12, tab == i ? lime : muted),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget home(InventoryViewModel vm) {
    final now = vm.clock();
    final list = vm.state.stock
        .where(
          (i) =>
              (location == '전체' || i.location == location) &&
              i.name.toLowerCase().contains(query.toLowerCase().trim()),
        )
        .toList();
    final counts = List.filled(4, 0);
    for (final i in list) {
      counts[bucket(daysLeft(now, i.due))]++;
    }
    if (group >= 0) {
      list.removeWhere((i) => bucket(daysLeft(now, i.due)) != group);
    }
    final order = {
      for (final (idx, item) in vm.state.items.indexed) item.id: idx,
    };
    list.sort((a, b) {
      final c = a.due.compareTo(b.due);
      return c == 0
          ? order[b.id]!.compareTo(order[a.id]!)
          : reverse
          ? -c
          : c;
    });
    final pad = MediaQuery.sizeOf(context).width <= 360 ? 10.0 : 16.0;
    final empty = vm.state.stock.isEmpty;
    return CustomScrollView(
      controller: scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            children: [
              HeroPanel(
                counts: counts,
                selected: group,
                onTap: (i) => setState(() => group = i == group ? -1 : i),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(pad, 10, pad, 5),
                child: Column(
                  children: [
                    Options(
                      const ['전체', ...locations],
                      location,
                      (loc) => setState(() => location = loc),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '보관 품목 ${list.length}',
                            style: label(19, ink, FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          tooltip: searching ? '검색 닫기' : '이름 검색',
                          onPressed: () => setState(() {
                            searching = !searching;
                            query = '';
                          }),
                          icon: Icon(searching ? Icons.close : Icons.search),
                        ),
                        TextButton.icon(
                          onPressed: () => setState(() => reverse = !reverse),
                          style: TextButton.styleFrom(
                            foregroundColor: muted,
                            padding: EdgeInsets.zero,
                          ),
                          icon: Icon(
                            reverse ? Icons.north : Icons.south,
                            size: 17,
                          ),
                          label: Text(reverse ? '기한 역순' : '기한순'),
                        ),
                      ],
                    ),
                    if (searching)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: TextFormField(
                          initialValue: query,
                          autofocus: true,
                          onChanged: (v) => setState(() => query = v),
                          decoration: const InputDecoration(
                            hintText: '품목 이름 검색',
                            prefixIcon: Icon(Icons.search),
                          ),
                        ),
                      ),
                    if (vm.syncFailed)
                      TextButton.icon(
                        onPressed: () => setState(() => tab = 2),
                        icon: const Icon(Icons.notifications_off_outlined),
                        label: const Text('재고는 저장됐어요. 알림 설정 확인하기'),
                      ),
                    if (list.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 35),
                        child: Column(
                          spacing: 10,
                          children: [
                            const Icon(
                              Icons.inventory_2_outlined,
                              size: 45,
                              color: muted,
                            ),
                            Text(
                              empty ? '보관 중인 품목이 없어요.' : '검색 결과가 없어요.',
                              style: label(16, muted),
                            ),
                            Soft(
                              empty ? '첫 품목 등록' : '필터 초기화',
                              empty ? add : clear,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(pad, 0, pad, 100),
          sliver: SliverList.builder(
            itemCount: list.length,
            itemBuilder: (ctx, index) {
              final item = list[index];
              return StockRow(
                item: item,
                now: now,
                open: () async {
                  final changed = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(builder: (_) => DetailView(id: item.id)),
                  );
                  if (changed == true && mounted) clear();
                },
                use: vm.busy
                    ? null
                    : () => process(context, vm, item, 1, false),
              );
            },
          ),
        ),
      ],
    );
  }
}

class HeroPanel extends StatelessWidget {
  const HeroPanel({
    super.key,
    required this.counts,
    required this.selected,
    required this.onTap,
  });
  final List<int> counts;
  final int selected;
  final ValueChanged<int> onTap;
  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final height = MediaQuery.textScalerOf(context).scale(35) + 130 + top;
    return Stack(
      children: [
        Container(
          height: height,
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage('assets/hero.webp'),
              fit: BoxFit.cover,
            ),
          ),
          foregroundDecoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                Color(0xf506170d),
                Color(0x7706190c),
                Colors.transparent,
              ],
              stops: [0, .47, .85],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(top: height - 25),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
            decoration: const BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: Row(
              children: [
                for (int i = 0; i < 4; i++) ...[
                  if (i > 0)
                    const SizedBox(
                      height: 34,
                      child: VerticalDivider(width: 1, color: line),
                    ),
                  Expanded(
                    child: Semantics(
                      selected: selected == i,
                      button: true,
                      child: GestureDetector(
                        onTap: () => onTap(i),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          decoration: BoxDecoration(
                            color: selected == i ? active : surface,
                            borderRadius: radius(14),
                          ),
                          child: Column(
                            children: [
                              Text(
                                buckets[i],
                                textAlign: TextAlign.center,
                                style: label(13, selected == i ? ink : muted),
                              ),
                              Text(
                                '${counts[i]}',
                                style: label(
                                  25,
                                  statusColors[i],
                                  FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Positioned(
          left: 23,
          right: 10,
          top: top + 32,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'FreshKeep',
                style: TextStyle(
                  fontSize: 35,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.5,
                  color: Colors.white,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '오늘까지 ${counts[1]}건  ·  기한 지남 ${counts[0]}건',
                style: label(15, Colors.white),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class StockRow extends StatelessWidget {
  const StockRow({
    super.key,
    required this.item,
    required this.now,
    required this.open,
    required this.use,
  });
  final Item item;
  final DateTime now;
  final VoidCallback open;
  final VoidCallback? use;
  @override
  Widget build(BuildContext context) {
    final small = MediaQuery.sizeOf(context).width <= 360;
    final stacked =
        MediaQuery.textScalerOf(context).scale(14) > 17 ||
        item.unit.length > 2 ||
        MediaQuery.sizeOf(context).width < 330;
    final info = InkWell(
      onTap: open,
      child: Row(
        children: [
          Picture(item, size: small ? 42 : 58),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: label(17, ink, FontWeight.w700),
                    ),
                    DueBadge(daysLeft(now, item.due)),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  '${item.location} · ${pretty(item.due, now)}',
                  style: label(13, muted, FontWeight.w500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final amount = Text('${item.remaining}${item.unit}', style: label(16));
    final useBtn = FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: Size(small ? 76 : 88, 44),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      onPressed: use,
      child: Text(
        '1${item.unit} 사용',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 14),
      ),
    );
    return Block(
      padding: 9,
      stacked
          ? Column(
              spacing: 10,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                info,
                Wrap(
                  spacing: 18,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [amount, useBtn],
                ),
              ],
            )
          : Row(
              spacing: 4,
              children: [
                Expanded(child: info),
                Column(spacing: 2, children: [amount, useBtn]),
              ],
            ),
    );
  }
}
