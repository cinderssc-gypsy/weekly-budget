import 'package:flutter_test/flutter_test.dart';
import 'package:weekly_budget/bill_pot.dart';
import 'package:weekly_budget/models.dart';

void main() {
  Bill bill(String name, int pence, BillFrequency f, int dueDay, {int dueMonth = 1}) =>
      Bill(id: name, name: name, amountPence: pence, frequency: f, dueDay: dueDay, dueMonth: dueMonth);

  // Paid £450 every Friday. Bills on staggered dates, plus a yearly one.
  final data = AppData(
    profile: PayProfile(
      frequency: PayFrequency.weekly,
      anchorPayday: DateTime(2026, 12, 18),
      usualPayPence: 45000,
    ),
    bills: [
      bill('Rent', 80000, BillFrequency.monthly, 1),
      bill('Council tax', 12000, BillFrequency.monthly, 1),
      bill('Energy', 9000, BillFrequency.monthly, 5),
      bill('Phone', 2000, BillFrequency.monthly, 16),
      bill('Netflix', 1099, BillFrequency.monthly, 17),
      bill('TV licence', 17450, BillFrequency.yearly, 1, dueMonth: 4),
    ],
  );
  final today = DateTime(2026, 12, 15);

  test('the pot needed today so every bill for a year is paid on time', () {
    // Checked separately with a day-by-day simulation: £594.31, tightest on
    // 1 April when rent, council tax and the TV licence land together.
    expect(requiredBillPot(data, today), 59431);
  });

  test('with that much, nothing is ever short', () {
    final plan = potPlan(data, today, 59431);
    expect(plan.covered, isTrue);
    expect(plan.lowest!.event.date, DateTime(2027, 4, 1));
    expect(plan.lowest!.potAfterPence, 0);
  });

  test('a penny less and a bill would be short', () {
    final plan = potPlan(data, today, 59430);
    expect(plan.covered, isFalse);
    expect(plan.firstShort!.event.date, DateTime(2027, 4, 1));
  });

  test('every payday puts in the weekly share', () {
    final plan = potPlan(data, today, 0);
    final paydays = plan.steps.where((s) => s.event.kind == PotEventKind.payday).toList();
    expect(paydays.first.event.date, DateTime(2026, 12, 18));
    expect(paydays.first.event.changePence, 24361);
    expect(paydays.length, 53);
  });

  test('pay lands before a bill due on the same day', () {
    final plan = potPlan(data, today, 59431);
    final jan1 = plan.steps.where((s) => s.event.date == DateTime(2027, 1, 1)).toList();
    expect(jan1.first.event.kind, PotEventKind.payday);
  });

  test('a known low-pay week is planned for in advance', () {
    // Fri 26 Mar only £100 comes in, less than the £243.61 bill share, so the
    // pot needs £143.61 more today to still get through 1 April.
    final low = AppData(profile: data.profile, bills: data.bills, payOverrides: {'2027-03-26': 10000});
    expect(requiredBillPot(low, today), 59431 + 14361);
    final step = potPlan(low, today, 0).steps.firstWhere((s) => s.event.date == DateTime(2027, 3, 26));
    expect(step.event.label, 'Payday (low pay)');
    expect(step.event.changePence, 10000);
  });

  test('a bigger pay week does not change the bill share', () {
    final high = AppData(profile: data.profile, bills: data.bills, payOverrides: {'2027-03-26': 90000});
    expect(requiredBillPot(high, today), 59431);
  });

  test('catching up when the pot starts short', () {
    expect(catchUpPerPayday(data, today, 10000), 7006);
    // The phone bill is due before payday, so starting with nothing can't work.
    expect(catchUpPerPayday(data, today, 0), isNull);
    expect(catchUpPerPayday(data, today, 59431), 0);
  });

  test('debt payments come out of the pot and stop once cleared', () {
    final d = AppData(
      profile: data.profile,
      debts: [
        Debt(
          id: 'k',
          name: 'Klarna',
          startPence: 6000,
          balancePence: 6000,
          balanceAt: DateTime(2026, 12, 1),
          paymentPence: 2000,
          frequency: BillFrequency.monthly,
          dueDay: 20,
        ),
      ],
    );
    final debtSteps = potPlan(d, today, 0).steps.where((s) => s.event.kind == PotEventKind.debt).toList();
    expect(debtSteps.map((s) => s.event.date), [DateTime(2026, 12, 20), DateTime(2027, 1, 20), DateTime(2027, 2, 20)]);
  });
}
