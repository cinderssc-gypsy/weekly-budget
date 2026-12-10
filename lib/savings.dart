// The savings game: pots, sunflowers, streaks, badges and challenges.
// Pure Dart, tested. Rewards habits, never the size of the amount, and
// only ever uses money left after the bill pot.

import 'budget_engine.dart';
import 'debts.dart';
import 'models.dart';

// --- Pots -------------------------------------------------------------------

int potSaved(SavingsPot p) => p.deposits.fold(0, (s, d) => s + d.pence);

int totalSaved(AppData data) => data.pots.fold(0, (s, p) => s + potSaved(p));

bool potComplete(SavingsPot p) => p.targetPence > 0 && potSaved(p) >= p.targetPence;

/// 0.0–1.0 towards the target. Pots without a target grow by amount saved:
/// full bloom at £250.
double potProgress(SavingsPot p) {
  final saved = potSaved(p);
  final goal = p.targetPence > 0 ? p.targetPence : 25000;
  final v = saved / goal;
  return v < 0 ? 0 : (v > 1 ? 1 : v);
}

/// Weekly amount for every pot that still has something to save.
int potsWeeklyPence(AppData data) =>
    data.pots.where((p) => !potComplete(p)).fold(0, (s, p) => s + p.weeklyPence);

/// What to save each week to hit [targetPence] by [date] from [from].
int suggestedWeekly(int targetPence, int savedPence, DateTime from, DateTime date) {
  final left = targetPence - savedPence;
  if (left <= 0) return 0;
  final weeks = daysBetween(from, date) / 7;
  if (weeks < 1) return left;
  return (left / weeks.floor()).ceil();
}

/// 25, 50, 75 or 100 – the last milestone a pot has passed.
int potMilestone(SavingsPot p) {
  if (p.targetPence <= 0) return 0;
  final v = potProgress(p);
  if (v >= 1) return 100;
  if (v >= 0.75) return 75;
  if (v >= 0.5) return 50;
  if (v >= 0.25) return 25;
  return 0;
}

/// What each pot gets when you feed them on payday (never more than it needs).
Map<String, int> feedAmounts(AppData data, int weeks) => {
      for (final p in data.pots)
        if (!potComplete(p) && p.weeklyPence > 0)
          p.id: p.targetPence > 0
              ? _min(p.weeklyPence * weeks, p.targetPence - potSaved(p))
              : p.weeklyPence * weeks,
    };

int _min(int a, int b) => a < b ? a : b;

// --- Periods ----------------------------------------------------------------

String periodKey(DateTime periodStart) => dateKey(periodStart);

PayPeriod previousPeriod(PayProfile profile, DateTime now) =>
    periodFor(profile, addDays(periodFor(profile, now).start, -1));

/// Finished pay periods since the app was first used that have no result yet,
/// oldest first.
List<PayPeriod> unrecordedPeriods(AppData data, DateTime now) {
  final profile = data.profile!;
  final started = dateOnly(data.startedAt ?? now);
  final list = <PayPeriod>[];
  var p = previousPeriod(profile, now);
  for (var i = 0; i < 60; i++) {
    // A period only counts if the app was in use for all of it.
    if (p.start.isBefore(started)) break;
    if (!data.game.periodResults.containsKey(periodKey(p.start))) list.add(p);
    p = periodFor(profile, addDays(p.start, -1));
  }
  return list.reversed.toList();
}

/// Money left at the end of [p] (negative if over), as the budget saw it.
int leftAtEndOf(AppData data, PayPeriod p) => summarise(data, addDays(p.nextPayday, -1)).leftPence;

/// Last pay period's leftover, if there is one waiting to be swept.
int? sweepWaiting(AppData data, DateTime now) {
  if (data.pots.isEmpty) return null;
  final prev = previousPeriod(data.profile!, now);
  final key = periodKey(prev.start);
  if (data.game.sweptPeriods.contains(key)) return null;
  final left = data.game.periodResults[key];
  return left != null && left > 0 ? left : null;
}

// --- Streaks ----------------------------------------------------------------

/// Counts back through pay periods. [hit] decides if a period counts; one
/// missed period per calendar month is forgiven so a bad week doesn't
/// wipe out a streak. The current period only counts once it's a hit.
int _streak(AppData data, DateTime now, bool Function(String key) hit) {
  final profile = data.profile!;
  final started = dateOnly(data.startedAt ?? now);
  final forgiven = <String>{};
  var p = periodFor(profile, now);
  var count = 0;
  for (var i = 0; i < 200; i++) {
    if (hit(periodKey(p.start))) {
      count++;
    } else if (i > 0) {
      // A miss: forgive one per calendar month, otherwise the streak ends here.
      final month = '${p.start.year}-${p.start.month}';
      if (!forgiven.add(month)) break;
    }
    // Stop after the pay period the app was first used in.
    if (!p.start.isAfter(started)) break;
    p = periodFor(profile, addDays(p.start, -1));
  }
  return count;
}

/// Paydays in a row the pots were fed.
int feedStreak(AppData data, DateTime now) => _streak(data, now, (k) => data.game.fedPeriods.contains(k));

/// Finished pay periods in a row that ended with money left.
int budgetStreak(AppData data, DateTime now) =>
    _streak(data, now, (k) => (data.game.periodResults[k] ?? -1) >= 0);

// --- Badges -----------------------------------------------------------------

class BadgeInfo {
  const BadgeInfo(this.id, this.title, this.description);
  final String id;
  final String title;
  final String description;
}

const badgeList = [
  BadgeInfo('first_pot', 'Seed planted', 'Made your first savings pot'),
  BadgeInfo('saved_10', 'First tenner', 'Saved your first £10'),
  BadgeInfo('saved_100', 'Ton up', 'Saved £100'),
  BadgeInfo('saved_500', 'Sunflower field', 'Saved £500'),
  BadgeInfo('saved_1000', 'Golden grand', 'Saved £1,000'),
  BadgeInfo('pot_filled', 'Full bloom', 'Filled a pot to its target'),
  BadgeInfo('fed_4', 'Regular gardener', 'Fed your pots 4 paydays in a row'),
  BadgeInfo('fed_12', 'Green fingers', 'Fed your pots 12 paydays in a row'),
  BadgeInfo('budget_4', 'Steady sunshine', 'Finished 4 pay weeks in a row with money left'),
  BadgeInfo('sweeper', 'Nothing wasted', 'Swept leftovers into a pot'),
  BadgeInfo('challenge', 'Challenge champ', 'Completed a weekly challenge'),
  BadgeInfo('bonus_week', 'Bonus week', 'Fed your pots on a 5th payday of the month'),
  BadgeInfo('debt_half', 'Halfway hero', 'Paid off half of a debt'),
  BadgeInfo('debt_free', 'Debt buster', 'Cleared a debt completely'),
];

/// Every badge the data currently qualifies for.
Set<String> qualifyingBadges(AppData data, DateTime now) {
  final out = <String>{};
  final saved = data.pots.fold<int>(0, (s, p) => s + p.deposits.where((d) => d.pence > 0).fold<int>(0, (a, d) => a + d.pence));
  if (data.pots.isNotEmpty) out.add('first_pot');
  if (saved >= 1000) out.add('saved_10');
  if (saved >= 10000) out.add('saved_100');
  if (saved >= 50000) out.add('saved_500');
  if (saved >= 100000) out.add('saved_1000');
  if (data.pots.any(potComplete)) out.add('pot_filled');
  if (data.profile != null) {
    final fs = feedStreak(data, now);
    if (fs >= 4) out.add('fed_4');
    if (fs >= 12) out.add('fed_12');
    if (budgetStreak(data, now) >= 4) out.add('budget_4');
    if (profileIsWeekly(data) && data.game.fedPeriods.any((k) => DateTime.parse(k).day >= 29)) out.add('bonus_week');
  }
  if (data.pots.any((p) => p.deposits.any((d) => d.kind == DepositKind.sweep))) out.add('sweeper');
  if (data.game.challengesDone > 0) out.add('challenge');
  if (data.debts.any((d) => debtProgress(d) >= 0.5)) out.add('debt_half');
  if (data.debts.any((d) => d.startPence > 0 && isPaidOff(d))) out.add('debt_free');
  return out;
}

bool profileIsWeekly(AppData data) => data.profile?.frequency == PayFrequency.weekly;

// --- Challenges -------------------------------------------------------------

class ChallengeInfo {
  const ChallengeInfo(this.id, this.title, this.description);
  final String id;
  final String title;
  final String description;
}

const challengeList = [
  ChallengeInfo('no_spend_2', 'Two no-spend days', 'Have 2 days this pay week where you spend nothing'),
  ChallengeInfo('extra_5', 'A fiver extra', 'Put £5 more than usual into a pot this week'),
  ChallengeInfo('money_left', 'Money to spare', 'Finish this pay week with money left over'),
];

ChallengeInfo challengeInfo(String id) => challengeList.firstWhere((c) => c.id == id, orElse: () => challengeList.first);

class ChallengeProgress {
  const ChallengeProgress(this.done, this.text);
  final bool done;
  final String text;
}

/// How a challenge is going in the pay period starting [periodStart].
ChallengeProgress challengeProgress(AppData data, String id, PayPeriod period, DateTime now) {
  final today = dateOnly(now);
  switch (id) {
    case 'no_spend_2':
      var days = 0;
      for (var d = period.start; d.isBefore(today) && d.isBefore(period.nextPayday); d = addDays(d, 1)) {
        final spent = data.spends.any((s) => daysBetween(s.date, d) == 0);
        if (!spent) days++;
      }
      return ChallengeProgress(days >= 2, days >= 2 ? 'Done! $days no-spend days' : '$days of 2 no-spend days so far');
    case 'extra_5':
      var extra = 0;
      for (final p in data.pots) {
        for (final d in p.deposits) {
          if ((d.kind == DepositKind.extra || d.kind == DepositKind.sweep) && period.contains(d.date)) extra += d.pence;
        }
      }
      return ChallengeProgress(extra >= 500, extra >= 500 ? 'Done! ${_money(extra)} extra saved' : '${_money(extra)} of £5.00 extra so far');
    case 'money_left':
      final result = data.game.periodResults[periodKey(period.start)];
      if (result != null) {
        return ChallengeProgress(result >= 0, result >= 0 ? 'Done! Finished with ${_money(result)} left' : 'Not this time. Next week!');
      }
      final left = summarise(data, now).leftPence;
      return ChallengeProgress(false, left >= 0 ? 'On track: ${_money(left)} left so far' : 'A little over so far. There\'s still time');
  }
  return const ChallengeProgress(false, '');
}

String _money(int pence) {
  final p = pence.abs();
  return '£${p ~/ 100}.${(p % 100).toString().padLeft(2, '0')}';
}

/// Everything set aside for savings each week: general savings plus every pot.
int weeklySavingsTotal(AppData data) => (data.profile?.weeklySavingsPence ?? 0) + potsWeeklyPence(data);
