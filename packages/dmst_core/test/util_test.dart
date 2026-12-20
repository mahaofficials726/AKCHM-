import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('dates render in IST', () {
    expect(DmstFormat.dateTime('2026-12-12T11:00:00.000Z'), '12 Dec 2026, 4:30 PM');
    expect(DmstFormat.dateTime(DateTime.utc(2026, 12, 12, 19, 0)), '13 Dec 2026, 12:30 AM');
    expect(DmstFormat.date('2026-12-12T20:00:00.000Z'), '13 Dec 2026');
    expect(DmstFormat.date('1990-05-01'), '1 May 1990');
    expect(DmstFormat.time('2026-12-12T06:35:00Z'), '12:05 PM');
    expect(DmstFormat.dateTime(null), '—');
    expect(DmstFormat.dateTime('garbage'), '—');
    expect(DmstFormat.apiDate(DateTime(2026, 3, 9)), '2026-03-09');
  });

  test('relative time', () {
    final DateTime now = DateTime.utc(2026, 12, 12, 12);
    expect(DmstFormat.relative(now.subtract(const Duration(seconds: 20)), now: now), 'Just now');
    expect(DmstFormat.relative(now.subtract(const Duration(minutes: 5)), now: now), '5 min ago');
    expect(DmstFormat.relative(now.subtract(const Duration(hours: 3)), now: now), '3 hr ago');
    expect(DmstFormat.relative(now.subtract(const Duration(days: 1)), now: now), 'Yesterday');
    expect(DmstFormat.relative(now.subtract(const Duration(days: 30)), now: now), '12 Nov 2026');
  });

  test('numbers, sizes, age', () {
    expect(DmstFormat.number(1234567), '12,34,567');
    expect(DmstFormat.number(999), '999');
    expect(DmstFormat.number(1000), '1,000');
    expect(DmstFormat.number(null), '—');
    expect(DmstFormat.fileSize(2 * 1024 * 1024), '2.0 MB');
    expect(DmstFormat.age('2000-12-13', now: DateTime(2026, 12, 12)), 25);
    expect(DmstFormat.text('  '), '—');
  });

  test('masks', () {
    expect(DmstMask.mobile('9876543210'), '••••••3210');
    expect(DmstMask.mobile('••••••3210'), '••••••3210');
    expect(DmstMask.mobileDisplay('9876543210'), '+91 98765 43210');
    expect(DmstMask.mobileDisplay('••••••3210'), '••••••3210');
    expect(DmstMask.email('lakshmi@example.com'), 'la•••••@example.com');
    expect(DmstMask.aadhaar('1234'), 'XXXX XXXX 1234');
    expect(DmstMask.aadhaar('XXXX XXXX 1234'), 'XXXX XXXX 1234');
    expect(DmstMask.mobile(null), '—');
  });

  test('enum labels and tones', () {
    expect(enumLabel('CORRECTION_REQUESTED'), 'Correction requested');
    expect(enumLabel('EXISTING_FAMILY'), 'Added to family');
    expect(enumLabel('SOME_NEW_VALUE'), 'Some new value');
    expect(enumLabel('inProgress'), 'In progress');
    expect(enumLabel(null), '—');
    expect(statusTone('APPROVED'), StatusTone.success);
    expect(statusTone('REJECTED'), StatusTone.danger);
    expect(statusTone('DRAFT'), StatusTone.neutral);
  });

  test('Json readers', () {
    final Map<String, dynamic> j = <String, dynamic>{
      's': 'x', 'n': '7', 'b': 'true', 'd': '2026-12-12T11:00:00.000Z',
      'm': <String, dynamic>{'a': 1},
      'l': <dynamic>[<String, dynamic>{'v': 1}, <String, dynamic>{'v': 2}],
      'ss': <dynamic>['a', 2],
    };
    expect(Json.string(j, 's'), 'x');
    expect(Json.string(j, 'zz', 'd'), 'd');
    expect(Json.stringOrNull(j, 'zz'), isNull);
    expect(Json.integer(j, 'n'), 7);
    expect(Json.boolean(j, 'b'), isTrue);
    expect(Json.date(j, 'd')!.isUtc, isTrue);
    expect(Json.map(j, 'm'), <String, dynamic>{'a': 1});
    expect(Json.list<int>(j, 'l', (Map<String, dynamic> e) => e['v'] as int), <int>[1, 2]);
    expect(Json.strings(j, 'ss'), <String>['a', '2']);
  });
}
