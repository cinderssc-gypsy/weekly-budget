import 'package:flutter_test/flutter_test.dart';
import 'package:weekly_budget/budget_engine.dart';
import 'package:weekly_budget/models.dart';
import 'package:weekly_budget/savings.dart';

void main() {
  // Paid £450 every Friday; started using the app on Fri 6 Nov 2026.
  final profile = PayProfile(
    frequency: PayFrequency.weekly,
    anchorPayday: DateTime(2026, 12, 18),
    usualPayPence: 45000,
  );

  SavingsPot pot({int weekly = 1000, int target = 30000, List<PotDeposit>? deposits}) =>
      SavingsPot(id: 'xmas', name: 'Christmas', weeklyPence: weekly, targetPence: target, deposits: deposits);

  PotDeposit dep(int pence, DepositKind kind, DateTime date) => PotDeposit(id: '$pence$date', pence: pence, date: date, kind: kind);

  group('pots', () {
    test('saved, progress and milestones', () {
      final p = pot(deposits: [dep(10000, DepositKind.feed, DateTime(2026, 12, 11)), dep(-1000, DepositKind.withdraw, DateTime(2026, 12, 12))]);
      expect(potSaved(p), 9000);
      expect(potProgress(p), closeTo(0.3, 1e-9));
      expect(potMilestone(p), 25);
      expect(potComplete(p), isFalse);
    });

    test('weekly amount to hit a target by a date', () {
      // £300 in 10 weeks = £30 a week
      expect(suggestedWeekly(30000, 0, DateTime(2026, 12, 10), DateTime(2027, 2, 18)), 3000);
      expect(suggestedWeekly(30000, 30000, DateTime(2026, 12, 10), DateTime(2027, 2, 18)), 0);
    });

    test('feeding never overfills a pot, and full pots stop counting', () {
      final nearlyFull = pot(weekly: 5000, deposits: [dep(28000, DepositKind.feed, DateTime(2026, 12, 4))]);
      final full = SavingsPot(id: 'f', name: 'Done', weeklyPence: 1000, targetPence: 100, deposits: [dep(100, DepositKind.feed, DateTime(2026, 12, 4))]);
      final data = AppData(profile: profile, pots: [nearlyFull, full]);
      expect(feedAmounts(data, 1), {'xmas': 2000});
      expect(potsWeeklyPence(data), 5000);
    });

    test('pot savings come out of spending money', () {
      final data = AppData(profile: profile, pots: [pot(weekly: 2500)]);
      expect(summarise(data, DateTime(2026, 12, 15)).savingsPence, 2500);
      expect(weeklySavingsTotal(data), 2500);
    });
  });

  group('streaks', () {
    final start = DateTime(2026, 11, 6);
    test('paydays in a row, with one miss a month forgiven', () {
      final data = AppData(profile: profile, startedAt: start);
      // Fed 6, 13, 20 Nov; missed 27 Nov (forgiven); fed 4, 11 Dec.
      data.game.fedPeriods.addAll(['2026-11-06', '2026-11-13', '2026-11-20', '2026-12-04', '2026-12-11']);
      expect(feedStreak(data, DateTime(2026, 12, 15)), 5);
    });

    test('two misses in one month ends the streak', () {
      final data = AppData(profile: profile, startedAt: start);
      data.game.fedPeriods.addAll(['2026-11-06', '2026-12-11']);
      // 4 Dec missed (forgiven, December), 27 Nov missed (forgiven, November),
      // 20 Nov missed: November's forgiveness is used up.
      expect(feedStreak(data, DateTime(2026, 12, 15)), 1);
    });

    test('this payday counts once fed, and does not break it before', () {
      final data = AppData(profile: profile, startedAt: start);
      data.game.fedPeriods.addAll(['2026-12-04', '2026-12-11']);
      expect(feedStreak(data, DateTime(2026, 12, 19)), 2); // 18 Dec not fed yet
      data.game.fedPeriods.add('2026-12-18');
      expect(feedStreak(data, DateTime(2026, 12, 19)), 3);
    });

    test('weeks that ended with money left', () {
      final data = AppData(profile: profile, startedAt: start);
      data.game.periodResults.addAll({'2026-11-27': 500, '2026-12-04': 0, '2026-12-11': 1200});
      expect(budgetStreak(data, DateTime(2026, 12, 19)), 3);
    });
  });

  group('periods and leftovers', () {
    test('finished periods since starting are found oldest first', () {
      final data = AppData(profile: profile, startedAt: DateTime(2026, 12, 4));
      final list = unrecordedPeriods(data, DateTime(2026, 12, 20));
      expect(list.map((p) => p.start), [DateTime(2026, 12, 4), DateTime(2026, 12, 11)]);
    });

    test('leftover waiting to be swept', () {
      final data = AppData(profile: profile, pots: [pot()]);
      data.game.periodResults['2026-12-11'] = 1240;
      expect(sweepWaiting(data, DateTime(2026, 12, 19)), 1240);
      data.game.sweptPeriods.add('2026-12-11');
      expect(sweepWaiting(data, DateTime(2026, 12, 19)), isNull);
    });

    test('no sweep when last week was over', () {
      final data = AppData(profile: profile, pots: [pot()]);
      data.game.periodResults['2026-12-11'] = -300;
      expect(sweepWaiting(data, DateTime(2026, 12, 19)), isNull);
    });
  });

  group('badges', () {
    test('saving milestones and first pot', () {
      final data = AppData(profile: profile, startedAt: DateTime(2026, 12, 1), pots: [
        pot(deposits: [dep(12000, DepositKind.sweep, DateTime(2026, 12, 12))]),
      ]);
      final b = qualifyingBadges(data, DateTime(2026, 12, 15));
      expect(b, containsAll(['first_pot', 'saved_10', 'saved_100', 'sweeper']));
      expect(b.contains('saved_500'), isFalse);
    });

    test('bonus week: fed on a 5th payday', () {
      final data = AppData(profile: profile, pots: [pot()]);
      data.game.fedPeriods.add('2027-01-29');
      expect(qualifyingBadges(data, DateTime(2027, 1, 30)), contains('bonus_week'));
    });
  });

  group('challenges', () {
    final period = PayPeriod(DateTime(2026, 12, 11), DateTime(2026, 12, 18));

    test('no-spend days', () {
      final data = AppData(profile: profile, spends: [
        Spend(id: 'a', amountPence: 500, category: 'Food', method: PayMethod.card, date: DateTime(2026, 12, 11, 9)),
        Spend(id: 'b', amountPence: 500, category: 'Food', method: PayMethod.card, date: DateTime(2026, 12, 13, 9)),
      ]);
      // 11th and 13th had spending; 12th and 14th didn't.
      expect(challengeProgress(data, 'no_spend_2', period, DateTime(2026, 12, 14, 20)).done, isFalse);
      expect(challengeProgress(data, 'no_spend_2', period, DateTime(2026, 12, 15, 8)).done, isTrue);
    });

    test('a fiver extra', () {
      final data = AppData(profile: profile, pots: [
        pot(deposits: [dep(300, DepositKind.extra, DateTime(2026, 12, 12)), dep(5000, DepositKind.feed, DateTime(2026, 12, 11))]),
      ]);
      expect(challengeProgress(data, 'extra_5', period, DateTime(2026, 12, 13)).done, isFalse);
      data.pots.first.deposits.add(dep(200, DepositKind.extra, DateTime(2026, 12, 13)));
      expect(challengeProgress(data, 'extra_5', period, DateTime(2026, 12, 13)).done, isTrue);
    });
  });
}
