import 'package:flutter_test/flutter_test.dart';
import 'package:weekly_budget/debts.dart';
import 'package:weekly_budget/models.dart';

void main() {
  Debt card({int balance = 120000, int payment = 10000, double apr = 0, List<DebtPayment>? payments}) => Debt(
        id: 'c',
        name: 'Credit card',
        startPence: 120000,
        balancePence: balance,
        balanceAt: DateTime(2026, 12, 1),
        paymentPence: payment,
        frequency: BillFrequency.monthly,
        dueDay: 20,
        aprPercent: apr,
        payments: payments,
      );

  test('payments after the balance date come off', () {
    final d = card(payments: [
      DebtPayment(id: '1', pence: 10000, date: DateTime(2026, 12, 5)),
      DebtPayment(id: '0', pence: 5000, date: DateTime(2026, 11, 20)), // before the balance: already in it
    ]);
    expect(debtRemaining(d), 110000);
    expect(debtPaidTotal(d), 15000);
    expect(debtProgress(d), closeTo(10000 / 120000, 1e-9));
  });

  test('no interest: 12 payments of £100 clear £1,200', () {
    final plan = payoffPlan(card(), DateTime(2026, 12, 10));
    expect(plan.payments.length, 12);
    expect(plan.payments.first.date, DateTime(2026, 12, 20));
    expect(plan.payoffDate, DateTime(2027, 11, 20));
    expect(plan.interestPence, 0);
  });

  test('interest makes it take longer', () {
    final plan = payoffPlan(card(apr: 24), DateTime(2026, 12, 10));
    expect(plan.clears, isTrue);
    expect(plan.payments.length, greaterThan(12));
    expect(plan.interestPence, greaterThan(0));
  });

  test('a payment that does not cover the interest never clears', () {
    final plan = payoffPlan(card(payment: 1000, apr: 30), DateTime(2026, 12, 10));
    expect(plan.clears, isFalse);
  });

  test('a paid-off debt drops out of the budget', () {
    final d = card(payments: [DebtPayment(id: '1', pence: 120000, date: DateTime(2026, 12, 5))]);
    expect(isPaidOff(d), isTrue);
    expect(debtAsBill(d), isNull);
    expect(milestone(d), 100);
  });

  test('the last payment is only what is left', () {
    final d = card(payments: [DebtPayment(id: '1', pence: 115000, date: DateTime(2026, 12, 5))]);
    expect(debtAsBill(d)!.amountPence, 5000);
  });

  test('budget bills include active debts', () {
    final data = AppData(debts: [card()]);
    expect(budgetBills(data).map((b) => b.name), ['Credit card']);
  });
}
