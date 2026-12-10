// Debt tracking maths. Pure Dart, tested.

import 'budget_engine.dart';
import 'models.dart';

/// What's still owed: the latest balance minus payments logged since.
int debtRemaining(Debt d) {
  var left = d.balancePence;
  for (final p in d.payments) {
    if (p.date.isAfter(d.balanceAt)) left -= p.pence;
  }
  return left < 0 ? 0 : left;
}

/// Everything paid towards this debt in the app.
int debtPaidTotal(Debt d) => d.payments.fold(0, (s, p) => s + p.pence);

/// 0.0 – 1.0 of the original amount paid off.
double debtProgress(Debt d) {
  if (d.startPence <= 0) return 1;
  final v = (d.startPence - debtRemaining(d)) / d.startPence;
  return v < 0 ? 0 : (v > 1 ? 1 : v);
}

bool isPaidOff(Debt d) => debtRemaining(d) == 0;

/// The regular payment treated as a bill, so it's set aside in the budget
/// and shows on the calendar. Null once the debt is paid off.
Bill? debtAsBill(Debt d) {
  final left = debtRemaining(d);
  if (left == 0 || d.paymentPence <= 0) return null;
  return Bill(
    id: 'debt-${d.id}',
    name: d.name,
    amountPence: d.paymentPence < left ? d.paymentPence : left,
    frequency: d.frequency,
    dueDay: d.dueDay,
    colorIndex: d.colorIndex,
  );
}

/// Bills plus regular debt payments: everything the budget sets aside for.
List<Bill> budgetBills(AppData data) => [
      ...data.bills,
      for (final d in data.debts)
        if (debtAsBill(d) case final b?) b,
    ];

class ScheduledPayment {
  const ScheduledPayment(this.date, this.pence, this.balanceAfterPence);
  final DateTime date;
  final int pence;
  final int balanceAfterPence;
}

class PayoffPlan {
  const PayoffPlan(this.payments, this.interestPence);

  /// Every payment until it's cleared. Empty if it never clears.
  final List<ScheduledPayment> payments;
  final int interestPence;

  bool get clears => payments.isNotEmpty;
  DateTime? get payoffDate => clears ? payments.last.date : null;
}

/// Projects payments from [from] until the debt is cleared, adding interest
/// each payment period when an APR is set. Gives up (never clears) if a
/// payment doesn't cover the interest or it would take over 50 years.
PayoffPlan payoffPlan(Debt d, DateTime from) {
  var balance = debtRemaining(d).toDouble();
  if (balance <= 0 || d.paymentPence <= 0) return const PayoffPlan([], 0);
  final bill = Bill(id: d.id, name: d.name, amountPence: d.paymentPence, frequency: d.frequency, dueDay: d.dueDay);
  final periodsPerYear = switch (d.frequency) {
    BillFrequency.weekly => 52,
    BillFrequency.monthly => 12,
    BillFrequency.yearly => 1,
  };
  final rate = d.aprPercent / 100 / periodsPerYear;

  final list = <ScheduledPayment>[];
  var interest = 0.0;
  var date = nextDueDate(bill, from);
  for (var i = 0; i < 2600; i++) {
    final charge = balance * rate;
    if (charge >= d.paymentPence) return PayoffPlan(const [], interest.round());
    balance += charge;
    interest += charge;
    final pay = balance < d.paymentPence ? balance : d.paymentPence.toDouble();
    balance -= pay;
    if (balance < 0.5) balance = 0;
    list.add(ScheduledPayment(date, pay.round(), balance.round()));
    if (balance == 0) return PayoffPlan(list, interest.round());
    date = nextDueDate(bill, addDays(date, 1));
  }
  return PayoffPlan(const [], interest.round());
}

/// Encouraging milestone reached, if any: 25, 50, 75 or 100 (% paid off).
int milestone(Debt d) {
  final p = debtProgress(d);
  if (p >= 1) return 100;
  if (p >= 0.75) return 75;
  if (p >= 0.5) return 50;
  if (p >= 0.25) return 25;
  return 0;
}
