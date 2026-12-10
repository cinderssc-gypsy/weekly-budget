import 'package:flutter_test/flutter_test.dart';
import 'package:weekly_budget/models.dart';
import 'package:weekly_budget/pay_calculator.dart';

void main() {
  final standard = parseTaxCode('1257L')!;

  test('40 hours at £12.71, 1257L, 5% pension', () {
    final r = calculatePay(PayInput(hours: 40, hourlyRatePence: 1271, taxCode: standard, pensionPercent: 5));
    expect(r.grossPence, 50840);
    expect(r.pensionPence, 2542);
    expect(r.taxPence, 4821);
    expect(r.niPence, 2131);
    expect(r.takeHomePence, 41346); // £413.46
  });

  test('overtime at time and a half plus Plan 2 student loan', () {
    final r = calculatePay(PayInput(
      hours: 40,
      hourlyRatePence: 1271,
      overtimeHours: 8,
      overtimeMultiplier: 1.5,
      taxCode: standard,
      pensionPercent: 5,
      studentLoans: [StudentLoanPlan.plan2],
    ));
    expect(r.grossPence, 66092);
    expect(r.studentLoanPence, 800); // £8, whole pounds only
    expect(r.takeHomePence, 50918);
  });

  test('Scottish rates', () {
    final r = calculatePay(PayInput(hours: 40, hourlyRatePence: 1271, taxCode: parseTaxCode('S1257L')!));
    expect(r.taxPence, 5253);
  });

  test('below the thresholds pays no tax or NI', () {
    final r = calculatePay(PayInput(hours: 16, hourlyRatePence: 1271, taxCode: standard));
    expect(r.taxPence, 0);
    expect(r.niPence, 0);
    expect(r.takeHomePence, r.grossPence);
  });

  test('fortnightly pay doubles the thresholds', () {
    final weekly = calculatePay(PayInput(hours: 40, hourlyRatePence: 1271, taxCode: standard));
    final fortnightly = calculatePay(PayInput(hours: 80, hourlyRatePence: 1271, taxCode: standard, weeksInPeriod: 2));
    expect((fortnightly.taxPence - weekly.taxPence * 2).abs() <= 1, isTrue);
    expect((fortnightly.niPence - weekly.niPence * 2).abs() <= 1, isTrue);
  });

  group('tax codes', () {
    test('BR taxes everything at 20%', () {
      final r = calculatePay(PayInput(hours: 40, hourlyRatePence: 1271, taxCode: parseTaxCode('BR')!));
      expect(r.taxPence, 10168);
    });
    test('NT means no tax', () {
      final r = calculatePay(PayInput(hours: 40, hourlyRatePence: 1271, taxCode: parseTaxCode('NT')!));
      expect(r.taxPence, 0);
    });
    test('emergency marker and spaces are ignored', () {
      expect(parseTaxCode('1257L W1')!.allowance, 12579);
      expect(parseTaxCode('1257lx')!.allowance, 12579);
    });
    test('K codes add to taxable pay', () {
      expect(parseTaxCode('K475')!.allowance, -4759);
    });
    test('nonsense is rejected', () {
      expect(parseTaxCode('hello'), isNull);
      expect(parseTaxCode(''), isNull);
    });
  });
}
