import 'package:flutter_test/flutter_test.dart';
import 'package:weekly_budget/models.dart';
import 'package:weekly_budget/year_summary.dart';

void main() {
  final profile = PayProfile(
    frequency: PayFrequency.weekly,
    anchorPayday: DateTime(2026, 12, 18),
    usualPayPence: 45000,
    weeklySavingsPence: 1000,
  );
  Bill bill(String name, int pence, int day) =>
      Bill(id: name, name: name, amountPence: pence, frequency: BillFrequency.monthly, dueDay: day);

  final data = AppData(
    profile: profile,
    startedAt: DateTime(2026, 12, 10, 8),
    bills: [bill('Rent', 80000, 1), bill('Phone', 2000, 16), bill('Netflix', 1099, 17)],
    payOverrides: {'2026-12-11': 50000},
    spends: [
      Spend(id: 'a', amountPence: 1000, category: 'Food', method: PayMethod.card, date: DateTime(2026, 12, 12)),
      Spend(id: 'b', amountPence: 9999, category: 'Food', method: PayMethod.card, date: DateTime(2026, 12, 5)), // before starting
    ],
    debts: [
      Debt(
        id: 'd',
        name: 'Card',
        startPence: 50000,
        balancePence: 50000,
        balanceAt: DateTime(2026, 12, 10),
        paymentPence: 5000,
        frequency: BillFrequency.monthly,
        dueDay: 15,
        payments: [DebtPayment(id: 'p', pence: 5000, date: DateTime(2026, 12, 15))],
      ),
    ],
  );

  test('counts from the day the app was first used', () {
    final y = yearSummary(data, DateTime(2026, 12, 20, 12));
    expect(y.from, DateTime(2026, 12, 10));
    expect(y.startedPartWay, isTrue);
    expect(y.paydays, 2); // 11 and 18 Dec
    expect(y.payPence, 95000); // £500 (edited) + £450
    expect(y.billsPence, 3099); // phone + Netflix; rent on 1 Dec was before starting
    expect(y.debtPence, 5000);
    expect(y.spendingPence, 1000);
    expect(y.leftPence, 95000 - 3099 - 5000 - 1000);
    expect(y.savingsPence, 2000);
  });

  test('runs across the new year month by month', () {
    final y = yearSummary(data, DateTime(2027, 1, 20));
    expect(y.from, DateTime(2027, 1, 1)); // a new calendar year starts fresh
    expect(y.months.length, 1);
    expect(y.billsPence, 80000 + 2000 + 1099);
  });

  test('tax year starts on 6 April', () {
    expect(yearStartFor(DateTime(2027, 4, 5), taxYear: true), DateTime(2026, 4, 6));
    expect(yearStartFor(DateTime(2027, 4, 6), taxYear: true), DateTime(2027, 4, 6));
    final y = yearSummary(data, DateTime(2027, 1, 20), taxYear: true);
    expect(y.from, DateTime(2026, 12, 10));
    expect(y.months.length, 2);
  });
}
