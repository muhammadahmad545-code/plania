import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plania/logic/rules.dart';
import 'package:plania/ui/common.dart';
import 'package:plania/ui/focus.dart';

void main() {
  group('custom repeats', () {
    test('every N days, weeks or months', () {
      expect(nextDue(DateTime(2026, 12, 10, 9), everyValue(2, 'week')), DateTime(2026, 12, 24, 9));
      expect(nextDue(DateTime(2026, 12, 10), everyValue(3, 'day')), DateTime(2026, 12, 13));
      expect(nextDue(DateTime(2026, 1, 31), everyValue(2, 'month')), DateTime(2026, 3, 31));
      expect(recurrenceLabel(everyValue(2, 'week')), 'Every 2 weeks');
      expect(recurrenceLabel(everyValue(1, 'day')), 'Daily');
    });

    test('on chosen weekdays', () {
      final monWedFri = onDaysValue([5, 1, 3]);
      expect(monWedFri, 'on:1,3,5');
      // Wednesday 9 Dec 2026 -> Friday 11 Dec -> Monday 14 Dec.
      expect(nextDue(DateTime(2026, 12, 9), monWedFri), DateTime(2026, 12, 11));
      expect(nextDue(DateTime(2026, 12, 11), monWedFri), DateTime(2026, 12, 14));
      expect(recurrenceLabel(monWedFri), 'On Mon, Wed, Fri');
    });

    test('only sensible values are accepted', () {
      expect(isValidRecurrence('weekly'), isTrue);
      expect(isValidRecurrence('every:2:week'), isTrue);
      expect(isValidRecurrence('on:1,7'), isTrue);
      expect(isValidRecurrence('every:0:day'), isFalse);
      expect(isValidRecurrence('on:9'), isFalse);
      expect(isValidRecurrence('sometimes'), isFalse);
    });
  });

  test('focus clock shows hours for long sessions', () {
    expect(fmtClock(const Duration(minutes: 25)), '25:00');
    expect(fmtClock(const Duration(minutes: 90)), '1:30:00');
  });

  test('Urdu text is written right to left, even with English words in it', () {
    expect(textDirectionFor('دودھ لینا ہے Milk'), TextDirection.rtl);
    expect(textDirectionFor('Buy دودھ'), TextDirection.ltr);
    expect(textDirectionFor('123 کام'), TextDirection.rtl);
    expect(textDirectionFor(''), TextDirection.ltr);
  });
}
