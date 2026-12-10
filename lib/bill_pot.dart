// The bill pot: all bills and debt payments as one pot, simulated day by day.
//
// Each payday puts the weekly share of every bill into the pot. Each bill or
// debt payment comes out on its real due date. Because months have 4 or 5
// paydays and bills land on different days, the pot dips and recovers; the
// money needed now is whatever keeps it from ever going below zero over the
// next year. A payday on a bill's due date counts first (pay usually lands
// first). Pay set for a particular payday is used, so a known low week is
// planned for.

import 'budget_engine.dart';
import 'debts.dart';
import 'models.dart';

enum PotEventKind { payday, bill, debt }

class PotEvent {
  const PotEvent(this.date, this.kind, this.label, this.changePence);
  final DateTime date;
  final PotEventKind kind;
  final String label;

  /// Positive: put into the pot. Negative: paid out.
  final int changePence;
}

class PotStep {
  const PotStep(this.event, this.potAfterPence);
  final PotEvent event;
  final int potAfterPence;
}

class PotPlan {
  const PotPlan({
    required this.startPence,
    required this.sharePerPaydayPence,
    required this.steps,
  });

  /// What's in the pot today.
  final int startPence;

  /// What each payday puts in.
  final int sharePerPaydayPence;

  /// Every payday and bill over the next year, with the pot after each.
  final List<PotStep> steps;

  PotStep? get lowest {
    PotStep? low;
    for (final s in steps) {
      if (s.event.kind == PotEventKind.payday) continue;
      if (low == null || s.potAfterPence < low.potAfterPence) low = s;
    }
    return low;
  }

  int get lowestPence => lowest == null ? startPence : (lowest!.potAfterPence < startPence ? lowest!.potAfterPence : startPence);

  /// True when every bill can be paid on its date.
  bool get covered => steps.every((s) => s.potAfterPence >= 0);

  /// The first bill that couldn't be paid in full, if any.
  PotStep? get firstShort {
    for (final s in steps) {
      if (s.potAfterPence < 0) return s;
    }
    return null;
  }
}

const potHorizonDays = 371; // 53 weeks

/// Every bill and debt payment from [from] (inclusive) for the next year,
/// plus every payday after today.
List<PotEvent> potEvents(AppData data, DateTime from, {int days = potHorizonDays}) {
  final profile = data.profile!;
  final start = dateOnly(from);
  final end = addDays(start, days);
  final bills = budgetBills(data);
  final share = weeklyBillsPence(bills) * (profile.frequency.days ~/ 7);
  final events = <PotEvent>[];

  // Each payday puts in its share of the bills, or all of that pay if it's
  // a low week and the pay doesn't stretch that far.
  var pay = periodFor(profile, start).nextPayday;
  while (pay.isBefore(end)) {
    final pence = payForPeriod(data, pay);
    final low = pence < share;
    events.add(PotEvent(pay, PotEventKind.payday, low ? 'Payday (low pay)' : 'Payday', low ? (pence < 0 ? 0 : pence) : share));
    pay = addDays(pay, profile.frequency.days);
  }

  for (final b in data.bills) {
    var d = nextDueDate(b, start);
    while (d.isBefore(end)) {
      events.add(PotEvent(d, PotEventKind.bill, b.name, -b.amountPence));
      d = nextDueDate(b, addDays(d, 1));
    }
  }

  // Debt payments stop once the debt would be cleared.
  for (final debt in data.debts) {
    final bill = debtAsBill(debt);
    if (bill == null) continue;
    var left = debtRemaining(debt);
    var d = nextDueDate(bill, start);
    while (d.isBefore(end) && left > 0) {
      final pay = debt.paymentPence < left ? debt.paymentPence : left;
      events.add(PotEvent(d, PotEventKind.debt, debt.name, -pay));
      left -= pay;
      d = nextDueDate(bill, addDays(d, 1));
    }
  }

  events.sort((a, b) {
    final c = a.date.compareTo(b.date);
    if (c != 0) return c;
    // Pay lands before bills on the same day.
    return (a.kind == PotEventKind.payday ? 0 : 1).compareTo(b.kind == PotEventKind.payday ? 0 : 1);
  });
  return events;
}

PotPlan potPlan(AppData data, DateTime from, int startPence) {
  final events = potEvents(data, from);
  final share = weeklyBillsPence(budgetBills(data)) * (data.profile!.frequency.days ~/ 7);
  var pot = startPence;
  final steps = <PotStep>[];
  for (final e in events) {
    pot += e.changePence;
    steps.add(PotStep(e, pot));
  }
  return PotPlan(startPence: startPence, sharePerPaydayPence: share, steps: steps);
}

/// The least the pot needs today so every bill and debt payment over the
/// next year is paid on time, with each payday adding its usual share.
int requiredBillPot(AppData data, DateTime from) {
  var run = 0, lowest = 0;
  for (final e in potEvents(data, from)) {
    run += e.changePence;
    if (run < lowest) lowest = run;
  }
  return -lowest;
}

/// If the pot starts with less than it needs, the extra each payday would
/// have to add so it never runs short. Null if a bill falls due before the
/// next payday that the pot can't cover (no payday can help with that).
int? catchUpPerPayday(AppData data, DateTime from, int startPence) {
  var run = startPence, paydays = 0, worst = 0;
  for (final e in potEvents(data, from)) {
    run += e.changePence;
    if (e.kind == PotEventKind.payday) {
      paydays++;
      continue;
    }
    if (run < 0) {
      if (paydays == 0) return null;
      final need = (-run / paydays).ceil();
      if (need > worst) worst = need;
    }
  }
  return worst;
}
