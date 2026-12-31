import 'package:flutter_test/flutter_test.dart';
import 'package:freshkeep/model/inventory.dart';
import 'package:freshkeep/service/reminders.dart';

final now = DateTime(2027, 1, 10, 10);
Item milk(int days, {int quantity = 1, int activated = 0}) => Item(
  id: 'milk$days',
  name: '우유',
  initial: 3,
  remaining: quantity,
  unit: '팩',
  activeFrom: calendarDay(now, activated),
  due: calendarDay(now, days),
);
const prefs = Preferences(enabled: true);
void main() {
  test('달력 경계와 월말', () {
    expect(dateKey(addMonths(DateTime(2028, 1, 31), 1)), '2028-02-29');
    expect(dateKey(addMonths(DateTime(2028, 2, 29), 12)), '2029-02-28');
    expect(daysLeft(DateTime(2026, 12, 31, 23, 59), DateTime(2027, 1, 1)), 1);
    expect([-1, 0, 1, 7, 8].map(bucket), [0, 1, 2, 2, 3]);
  });
  test('D-3 등록 시 남은 알림일과 수량', () {
    final jobs = plan(
      Inventory(items: [milk(3, quantity: 2)], prefs: prefs),
      now,
    ).jobs;
    expect(jobs.map((j) => j['id']), [20270112, 20270114]);
    expect(jobs.first['body'], '우유 2팩 · 내일까지');
  });
  test('지나간 시각, 전량 사용, 기한 후 등록, 기존 D+1', () {
    expect(plan(Inventory(items: [milk(7)], prefs: prefs), now).jobs.length, 2);
    expect(
      plan(Inventory(items: [milk(10, quantity: 0)], prefs: prefs), now).jobs,
      isEmpty,
    );
    final early = DateTime(2027, 1, 10, 8);
    expect(
      plan(Inventory(items: [milk(-1)], prefs: prefs), early).jobs,
      isEmpty,
    );
    expect(
      plan(
        Inventory(items: [milk(-1, activated: -3)], prefs: prefs),
        early,
      ).jobs.single['id'],
      20270110,
    );
  });
  test('날짜별 묶음, 최종 알림 교체, 권한과 설정', () {
    final jobs = plan(
      Inventory(items: [milk(3), milk(9)], prefs: prefs),
      now,
    ).jobs;
    expect(jobs.first['title'], contains('2건'));
    expect(
      plan(
        Inventory(
          items: [milk(3)],
          prefs: prefs.change(one: false, onDay: true),
        ),
        now,
      ).jobs.single['id'],
      20270113,
    );
    expect(plan(Inventory(items: [milk(3)]), now).jobs, isEmpty);
    expect(
      plan(
        Inventory(
          items: [milk(1)],
          prefs: prefs.change(minute: 1080, skip: dateKey(now)),
        ),
        now,
      ).jobs.single['id'],
      20270112,
    );
  });
  test('가까운 60일 우선 예약', () {
    final p = plan(
      Inventory(
        items: List.generate(65, (i) => milk(i + 1)),
        prefs: prefs.change(one: false, seven: false),
      ),
      now,
    );
    expect(p.jobs.length, 60);
    expect(p.waiting, 5);
  });
}
