// Running totals for the year so far. Pure Dart, tested.

import 'budget_engine.dart';
import 'models.dart';
import 'savings.dart';

class MonthTotals {
  MonthTotals(this.year, this.month);
  final int year;
  final int month;
  int payPence = 0;
  int billsPence = 0;
  int debtPence = 0;
  int spendingPence = 0;
  int paydays = 0;

  int get leftPence => payPence - billsPence - debtPence - spendingPence;
}

class YearSummary {
  const YearSummary({required this.from, required this.to, required this.yearStart, required this.months, required this.savingsPence});

  /// The day counting starts: the year start, or the day the app was first used if later.
  final DateTime from;
  final DateTime to;
  final DateTime yearStart;

  /// Oldest month first.
  final List<MonthTotals> months;

  /// Planned savings from the paydays counted.
  final int savingsPence;

  int _sum(int Function(MonthTotals m) f) => months.fold(0, (s, m) => s + f(m));
  int get payPence => _sum((m) => m.payPence);
  int get billsPence => _sum((m) => m.billsPence);
  int get debtPence => _sum((m) => m.debtPence);
  int get spendingPence => _sum((m) => m.spendingPence);
  int get paydays => _sum((m) => m.paydays);
  int get leftPence => payPence - billsPence - debtPence - spendingPence;
  bool get startedPartWay => from.isAfter(yearStart);
}

/// The start of the year containing [now]: 1 January, or 6 April for the tax year.
DateTime yearStartFor(DateTime now, {required bool taxYear}) {
  if (!taxYear) return DateTime(now.year, 1, 1);
  final thisYears = DateTime(now.year, 4, 6);
  return dateOnly(now).isBefore(thisYears) ? DateTime(now.year - 1, 4, 6) : thisYears;
}

YearSummary yearSummary(AppData data, DateTime now, {bool taxYear = false}) {
  final profile = data.profile!;
  final to = dateOnly(now);
  final yearStart = yearStartFor(now, taxYear: taxYear);
  final started = dateOnly(data.startedAt ?? now);
  final from = started.isAfter(yearStart) ? started : yearStart;

  bool inRange(DateTime d) {
    final day = dateOnly(d);
    return !day.isBefore(from) && !day.isAfter(to);
  }

  final months = <MonthTotals>[];
  final byKey = <String, MonthTotals>{};
  var y = from.year, m = from.month;
  while (y < to.year || (y == to.year && m <= to.month)) {
    final mt = MonthTotals(y, m);
    months.add(mt);
    byKey['$y-$m'] = mt;
    m++;
    if (m > 12) {
      m = 1;
      y++;
    }
  }
  MonthTotals? monthOf(DateTime d) => byKey['${d.year}-${d.month}'];

  for (final mt in months) {
    for (final p in paydaysInMonth(profile, mt.year, mt.month)) {
      if (!inRange(p)) continue;
      mt.payPence += data.payOverrides[dateKey(p)] ?? profile.usualPayPence;
      mt.paydays++;
    }
    for (final b in data.bills) {
      for (final d in billDatesInMonth(b, mt.year, mt.month)) {
        if (inRange(d)) mt.billsPence += b.amountPence;
      }
    }
  }
  for (final debt in data.debts) {
    for (final p in debt.payments) {
      if (inRange(p.date)) monthOf(p.date)?.debtPence += p.pence;
    }
  }
  for (final s in data.spends) {
    if (inRange(s.date)) monthOf(s.date)?.spendingPence += s.amountPence;
  }

  final paydays = months.fold<int>(0, (s, m) => s + m.paydays);
  final weeks = profile.frequency.days ~/ 7;
  return YearSummary(
    from: from,
    to: to,
    yearStart: yearStart,
    months: months,
    savingsPence: paydays * weeks * weeklySavingsTotal(data),
  );
}
