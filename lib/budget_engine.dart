// The budget maths. Pure functions only – no Flutter – so it is easy to test.

import 'bill_pot.dart';
import 'debts.dart';
import 'models.dart';
import 'savings.dart';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Adds whole calendar days. Built from fields so clock changes (BST/GMT)
/// never shift the date.
DateTime addDays(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

/// Whole calendar days from [a] to [b] (negative if b is before a).
int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day)
        .difference(DateTime.utc(a.year, a.month, a.day))
        .inDays;

int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

class PayPeriod {
  const PayPeriod(this.start, this.nextPayday);

  /// The payday this period began on.
  final DateTime start;

  /// The next payday (the first day of the following period).
  final DateTime nextPayday;

  int get lengthDays => daysBetween(start, nextPayday);
  bool contains(DateTime d) {
    final day = dateOnly(d);
    return !day.isBefore(start) && day.isBefore(nextPayday);
  }
}

/// The pay period that [today] falls in.
PayPeriod periodFor(PayProfile profile, DateTime today) {
  final len = profile.frequency.days;
  final anchor = dateOnly(profile.anchorPayday);
  final diff = daysBetween(anchor, today);
  final k = (diff / len).floor();
  final start = addDays(anchor, k * len);
  return PayPeriod(start, addDays(start, len));
}

/// A bill's fair share of each week: monthly × 12 ÷ 52, yearly ÷ 52.
/// Rounded up to the next penny so a year of shares always covers the bill.
int weeklyAmountPence(Bill bill) => switch (bill.frequency) {
      BillFrequency.weekly => bill.amountPence,
      BillFrequency.monthly => (bill.amountPence * 12 / 52).ceil(),
      BillFrequency.yearly => (bill.amountPence / 52).ceil(),
    };

int weeklyBillsPence(List<Bill> bills) =>
    bills.fold(0, (sum, b) => sum + weeklyAmountPence(b));

/// The first date on or after [from] that [bill] is due.
DateTime nextDueDate(Bill bill, DateTime from) {
  final f = dateOnly(from);
  switch (bill.frequency) {
    case BillFrequency.weekly:
      final ahead = (bill.dueDay - f.weekday + 7) % 7;
      return addDays(f, ahead);
    case BillFrequency.monthly:
      var y = f.year, m = f.month;
      var due = DateTime(y, m, _clampDay(bill.dueDay, y, m));
      if (due.isBefore(f)) {
        m += 1;
        if (m > 12) {
          m = 1;
          y += 1;
        }
        due = DateTime(y, m, _clampDay(bill.dueDay, y, m));
      }
      return due;
    case BillFrequency.yearly:
      var y = f.year;
      var due = DateTime(y, bill.dueMonth, _clampDay(bill.dueDay, y, bill.dueMonth));
      if (due.isBefore(f)) {
        y += 1;
        due = DateTime(y, bill.dueMonth, _clampDay(bill.dueDay, y, bill.dueMonth));
      }
      return due;
  }
}

int _clampDay(int day, int year, int month) {
  final max = daysInMonth(year, month);
  if (day < 1) return 1;
  return day > max ? max : day;
}

class BillDue {
  const BillDue(this.bill, this.date);
  final Bill bill;
  final DateTime date;
}

/// Bills that fall due from today up to (not including) the next payday.
List<BillDue> billsDueBefore(List<Bill> bills, DateTime today, DateTime nextPayday) {
  final list = <BillDue>[];
  for (final b in bills) {
    final due = nextDueDate(b, today);
    if (due.isBefore(dateOnly(nextPayday))) list.add(BillDue(b, due));
  }
  list.sort((a, b) => a.date.compareTo(b.date));
  return list;
}

/// Every date in the given month that [bill] is due.
List<DateTime> billDatesInMonth(Bill bill, int year, int month) {
  final dim = daysInMonth(year, month);
  switch (bill.frequency) {
    case BillFrequency.weekly:
      final first = DateTime(year, month, 1);
      final offset = (bill.dueDay - first.weekday + 7) % 7;
      return [for (var d = 1 + offset; d <= dim; d += 7) DateTime(year, month, d)];
    case BillFrequency.monthly:
      return [DateTime(year, month, _clampDay(bill.dueDay, year, month))];
    case BillFrequency.yearly:
      return bill.dueMonth == month ? [DateTime(year, month, _clampDay(bill.dueDay, year, month))] : [];
  }
}

/// Every payday in the given month.
List<DateTime> paydaysInMonth(PayProfile profile, int year, int month) {
  final len = profile.frequency.days;
  final monthStart = DateTime(year, month, 1);
  var d = periodFor(profile, monthStart).start;
  if (d.isBefore(monthStart)) d = addDays(d, len);
  final list = <DateTime>[];
  while (d.month == month && d.year == year) {
    list.add(d);
    d = addDays(d, len);
  }
  return list;
}

/// The due date before [due] (one bill cycle earlier).
DateTime previousDueDate(Bill bill, DateTime due) {
  switch (bill.frequency) {
    case BillFrequency.weekly:
      return addDays(due, -7);
    case BillFrequency.monthly:
      var y = due.year, m = due.month - 1;
      if (m < 1) {
        m = 12;
        y -= 1;
      }
      return DateTime(y, m, _clampDay(bill.dueDay, y, m));
    case BillFrequency.yearly:
      final y = due.year - 1;
      return DateTime(y, bill.dueMonth, _clampDay(bill.dueDay, y, bill.dueMonth));
  }
}

/// How much of the bank balance belongs to one bill.
class BillReserve {
  const BillReserve(this.bill, this.pence, this.due, this.paydays, this.coveredPence);
  final Bill bill;

  /// What to keep back from the balance for this bill.
  final int pence;
  final DateTime due;

  /// Paydays from the next one up to the due date (0 = due before payday).
  final int paydays;

  /// What those paydays' weekly set-asides cover.
  final int coveredPence;

  bool get dueBeforePayday => paydays == 0;
}

/// What to keep back from a bank balance checked on [from] so every bill can
/// still be paid. A bill due before the next payday is kept in full. For a
/// later bill, each payday up to its due date puts aside its weekly share;
/// only the part those paydays can't cover comes from the balance now.
/// A payday on the due date counts (pay usually lands first).
List<BillReserve> billReserves(
    List<Bill> bills, DateTime from, DateTime nextPayday, int periodDays) {
  final payday = dateOnly(nextPayday);
  final weeksPerPeriod = periodDays ~/ 7;
  final list = <BillReserve>[];
  for (final b in bills) {
    final due = nextDueDate(b, from);
    if (due.isBefore(payday)) {
      list.add(BillReserve(b, b.amountPence, due, 0, 0));
      continue;
    }
    final paydays = daysBetween(payday, due) ~/ periodDays + 1;
    final covered = weeklyAmountPence(b) * weeksPerPeriod * paydays;
    final keep = b.amountPence - covered;
    if (keep > 0) list.add(BillReserve(b, keep, due, paydays, covered));
  }
  list.sort((a, b) => a.due.compareTo(b.due));
  return list;
}

enum BudgetStatus { good, tight, over }

class BudgetSummary {
  const BudgetSummary({
    required this.period,
    required this.payPence,
    required this.billsSetAsidePence,
    required this.savingsPence,
    required this.spentPence,
    required this.spentTodayPence,
    required this.daysLeft,
    this.balance,
  });

  final PayPeriod period;
  final int payPence;

  /// Set when the user checked in with their bank balance this pay period.
  /// The budget then starts from that balance instead of the pay.
  final BalanceCheck? balance;
  bool get fromBalance => balance != null;

  /// Weekly bill set-asides, or with a balance check, what's kept back for bills.
  final int billsSetAsidePence;
  final int savingsPence;
  final int spentPence;
  final int spentTodayPence;

  /// Days from today up to payday, counting today.
  final int daysLeft;

  /// What this pay can be spent on after bills and savings are put aside.
  int get spendablePence => (balance?.pence ?? payPence) - billsSetAsidePence - savingsPence;

  int get leftPence => spendablePence - spentPence;

  /// Today's share of what was left this morning, minus anything spent today.
  /// Rounded down so the app never promises more than there is.
  int get safeTodayPence {
    final leftThisMorning = spendablePence - (spentPence - spentTodayPence);
    final daily = (leftThisMorning / daysLeft).floor();
    return daily - spentTodayPence;
  }

  BudgetStatus get status {
    if (leftPence < 0) return BudgetStatus.over;
    if (safeTodayPence < 0) return BudgetStatus.tight;
    return BudgetStatus.good;
  }
}

/// Pay received in the period starting [periodStart] (an override if the
/// user edited it, otherwise their usual pay).
int payForPeriod(AppData data, DateTime periodStart) =>
    data.payOverrides[dateKey(periodStart)] ?? data.profile!.usualPayPence;

BudgetSummary summarise(AppData data, DateTime now) {
  final profile = data.profile!;
  final today = dateOnly(now);
  final period = periodFor(profile, today);
  final weeks = period.lengthDays ~/ 7;

  // A balance check only counts in the pay period it was made in.
  final check = data.balanceCheck;
  final balance = check != null && period.contains(check.at) && !check.at.isAfter(now) ? check : null;

  var spent = 0, spentToday = 0;
  for (final s in data.spends) {
    if (!period.contains(s.date)) continue;
    // Spending before a balance check is already reflected in that balance.
    if (balance != null && !s.date.isAfter(balance.at)) continue;
    spent += s.amountPence;
    if (daysBetween(s.date, today) == 0) spentToday += s.amountPence;
  }

  final billsPence = balance == null
      ? weeklyBillsPence(budgetBills(data)) * weeks
      : requiredBillPot(data, balance.at);

  return BudgetSummary(
    period: period,
    payPence: payForPeriod(data, period.start),
    billsSetAsidePence: billsPence,
    savingsPence: weeklySavingsTotal(data) * weeks,
    spentPence: spent,
    spentTodayPence: spentToday,
    daysLeft: daysBetween(today, period.nextPayday),
    balance: balance,
  );
}

enum AffordVerdict { yes, tight, notNow }

class AffordResult {
  const AffordResult(this.verdict, this.leftTodayPence, this.leftPeriodPence);
  final AffordVerdict verdict;
  final int leftTodayPence;
  final int leftPeriodPence;
}

AffordResult checkAfford(BudgetSummary s, int pricePence) {
  final today = s.safeTodayPence - pricePence;
  final period = s.leftPence - pricePence;
  final verdict = today >= 0
      ? AffordVerdict.yes
      : period >= 0
          ? AffordVerdict.tight
          : AffordVerdict.notNow;
  return AffordResult(verdict, today, period);
}

/// For weekly pay: the 5th payday of the next month (this month included)
/// that has five paydays, if one comes up within the next ~3 months.
DateTime? nextFifthPayday(PayProfile profile, DateTime today) {
  if (profile.frequency != PayFrequency.weekly) return null;
  final t = dateOnly(today);
  for (var i = 0; i < 3; i++) {
    final monthStart = DateTime(t.year, t.month + i, 1);
    var first = periodFor(profile, monthStart).start;
    if (first.isBefore(monthStart)) first = addDays(first, 7);
    final fifth = addDays(first, 28);
    if (fifth.month == monthStart.month && !fifth.isBefore(t)) return fifth;
  }
  return null;
}

/// Turns typed text like "£1,234.5" into pence. Returns null if it isn't a number.
int? parsePence(String text) {
  final cleaned = text.replaceAll(RegExp(r'[£,\s]'), '');
  if (cleaned.isEmpty) return null;
  final v = double.tryParse(cleaned);
  if (v == null || v.isNaN || v.isInfinite) return null;
  return (v * 100).round();
}
