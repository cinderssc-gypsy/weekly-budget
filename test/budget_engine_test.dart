import 'package:flutter_test/flutter_test.dart';
import 'package:weekly_budget/budget_engine.dart';
import 'package:weekly_budget/format.dart';
import 'package:weekly_budget/models.dart';

Bill bill(String name, int pence, BillFrequency f, int dueDay, {int dueMonth = 1}) =>
    Bill(id: name, name: name, amountPence: pence, frequency: f, dueDay: dueDay, dueMonth: dueMonth);

void main() {
  // Sample from the mockups: £450 a week, paid Fridays, today Tue 15 Dec 2026.
  final profile = PayProfile(
    frequency: PayFrequency.weekly,
    anchorPayday: DateTime(2026, 12, 18), // a Friday, in the future
    usualPayPence: 45000,
    weeklySavingsPence: 3000,
  );
  final bills = [
    bill('Rent', 80000, BillFrequency.monthly, 1),
    bill('Council tax', 12000, BillFrequency.monthly, 1),
    bill('Energy', 9000, BillFrequency.monthly, 5),
    bill('Phone', 2000, BillFrequency.monthly, 16),
    bill('Netflix', 1099, BillFrequency.monthly, 17),
    bill('TV licence', 17450, BillFrequency.yearly, 1, dueMonth: 4),
  ];
  final today = DateTime(2026, 12, 15, 13, 30);

  group('bill smoothing', () {
    test('monthly bills become monthly x 12 / 52', () {
      expect(weeklyAmountPence(bills[0]), 18462); // £800 -> £184.62
      expect(weeklyAmountPence(bills[3]), 462); // £20 -> £4.62
    });
    test('yearly bills become yearly / 52', () {
      expect(weeklyAmountPence(bills[5]), 336); // £174.50 -> £3.36
    });
    test('total matches the mockup', () {
      expect(weeklyBillsPence(bills), 24361); // £243.61 (each share rounded up)
    });
  });

  group('pay periods', () {
    test('weekly period with an anchor in the future', () {
      final p = periodFor(profile, today);
      expect(p.start, DateTime(2026, 12, 11));
      expect(p.nextPayday, DateTime(2026, 12, 18));
    });
    test('payday itself starts a new period', () {
      final p = periodFor(profile, DateTime(2026, 12, 18));
      expect(p.start, DateTime(2026, 12, 18));
    });
    test('fortnightly periods are 14 days', () {
      final f = profile.copyWith(frequency: PayFrequency.fortnightly);
      final p = periodFor(f, today);
      expect(p.lengthDays, 14);
      expect(p.contains(today), isTrue);
    });
    test('periods stay on the right day across the clocks changing', () {
      final p = periodFor(profile, DateTime(2027, 4, 2)); // after BST starts
      expect(p.start.weekday, DateTime.friday);
      expect(p.start, DateTime(2027, 4, 2));
    });
  });

  group('safe to spend', () {
    final data = AppData(profile: profile, bills: bills, spends: [
      Spend(id: '1', amountPence: 3420, category: 'Food', method: PayMethod.card, date: DateTime(2026, 12, 12)),
      Spend(id: '2', amountPence: 1850, category: 'Transport', method: PayMethod.card, date: DateTime(2026, 12, 14)),
      Spend(id: '3', amountPence: 845, category: 'Food', method: PayMethod.cash, date: DateTime(2026, 12, 14)),
      // Last week's spending must not count.
      Spend(id: '4', amountPence: 9999, category: 'Fun', method: PayMethod.card, date: DateTime(2026, 12, 10)),
    ]);

    test('matches the mockup numbers', () {
      final s = summarise(data, today);
      expect(s.spendablePence, 17639); // 450 - 243.61 - 30
      expect(s.spentPence, 6115);
      expect(s.leftPence, 11524); // £115.24
      expect(s.daysLeft, 3);
      expect(s.safeTodayPence, 3841); // £115.24 / 3, rounded down
      expect(s.status, BudgetStatus.good);
    });

    test('spending today comes off today\'s amount', () {
      final d = AppData(profile: profile, bills: bills, spends: [
        ...data.spends,
        Spend(id: '5', amountPence: 1000, category: 'Food', method: PayMethod.card, date: today),
      ]);
      expect(summarise(d, today).safeTodayPence, 2841);
    });

    test('an edited pay for this week is used', () {
      final d = AppData(profile: profile, bills: bills, spends: data.spends, payOverrides: {'2026-12-11': 50000});
      expect(summarise(d, today).payPence, 50000);
    });

    test('statuses', () {
      final over = AppData(profile: profile, bills: bills, spends: [
        Spend(id: 'x', amountPence: 20000, category: 'Fun', method: PayMethod.card, date: DateTime(2026, 12, 12)),
      ]);
      expect(summarise(over, today).status, BudgetStatus.over);
      final tight = AppData(profile: profile, bills: bills, spends: [
        Spend(id: 'y', amountPence: 8000, category: 'Fun', method: PayMethod.card, date: today),
      ]);
      expect(summarise(tight, today).status, BudgetStatus.tight);
    });
  });

  group('bank balance check-in', () {
    final checkedAt = DateTime(2026, 12, 15, 9, 0);

    test('keeps back the right amount for each bill', () {
      final r = billReserves(bills, checkedAt, DateTime(2026, 12, 18), 7);
      int of(String name) => r.firstWhere((x) => x.bill.name == name).pence;
      expect(of('Phone'), 2000); // due before payday: kept in full
      expect(of('Netflix'), 1099);
      // Rent £800 on 1 Jan: 3 paydays (18, 25 Dec, 1 Jan) cover 3 × £184.62.
      expect(of('Rent'), 24614);
      expect(of('Council tax'), 3690);
      expect(of('Energy'), 2769); // 5 Jan: same 3 paydays
      expect(of('TV licence'), 12410); // 1 Apr: 15 paydays × £3.36
      expect(r.fold<int>(0, (s, x) => s + x.pence), 46582);
    });

    test('works from the balance, ignoring spending before the check', () {
      final d = AppData(
        profile: profile,
        bills: bills,
        balanceCheck: BalanceCheck(pence: 100000, at: checkedAt),
        spends: [
          Spend(id: 'a', amountPence: 5000, category: 'Food', method: PayMethod.card, date: DateTime(2026, 12, 14)),
          Spend(id: 'b', amountPence: 1000, category: 'Food', method: PayMethod.card, date: today),
        ],
      );
      final s = summarise(d, today);
      expect(s.fromBalance, isTrue);
      // Needed for bills is the whole-year bill pot (£594.31), not just the next due dates.
      expect(s.billsSetAsidePence, 59431);
      expect(s.spendablePence, 37569); // 1000 - 594.31 - 30 savings
      expect(s.spentPence, 1000);
      expect(s.leftPence, 36569);
      expect(s.safeTodayPence, 11523);
    });

    test('a check from last pay period is ignored', () {
      final d = AppData(
        profile: profile,
        bills: bills,
        balanceCheck: BalanceCheck(pence: 1, at: DateTime(2026, 12, 9)),
      );
      expect(summarise(d, today).fromBalance, isFalse);
    });

    test('a bill fully covered by the paydays before it keeps nothing', () {
      final b = bill('Gym', 1000, BillFrequency.weekly, DateTime.monday); // Mon 21 Dec: Friday's pay covers it
      expect(billReserves([b], checkedAt, DateTime(2026, 12, 18), 7), isEmpty);
    });

    test('fortnightly pay: each payday covers two weeks', () {
      final r = billReserves([bills[0]], checkedAt, DateTime(2026, 12, 18), 14);
      expect(r.single.paydays, 2); // 18 Dec and 1 Jan
      expect(r.single.pence, 80000 - 18462 * 2 * 2); // £61.52
    });

    test('monthly bill on the 31st: previous due date in a short month', () {
      final b = bill('x', 100, BillFrequency.monthly, 31);
      expect(previousDueDate(b, DateTime(2027, 3, 31)), DateTime(2027, 2, 28));
      expect(previousDueDate(b, DateTime(2027, 1, 31)), DateTime(2026, 12, 31));
    });
  });

  group('can I afford it', () {
    final s = summarise(AppData(profile: profile, bills: bills, spends: [
      Spend(id: '1', amountPence: 6115, category: 'Food', method: PayMethod.card, date: DateTime(2026, 12, 12)),
    ]), today);

    test('fits today', () {
      final r = checkAfford(s, 2499);
      expect(r.verdict, AffordVerdict.yes);
      expect(r.leftTodayPence, 1342);
      expect(r.leftPeriodPence, 9025);
    });
    test('tight', () => expect(checkAfford(s, 6000).verdict, AffordVerdict.tight));
    test('not now', () => expect(checkAfford(s, 20000).verdict, AffordVerdict.notNow));
  });

  group('bills due', () {
    test('only bills before payday, in date order', () {
      final due = billsDueBefore(bills, today, DateTime(2026, 12, 18));
      expect(due.map((d) => d.bill.name), ['Phone', 'Netflix']);
    });
    test('monthly bill on the 31st falls on the last day of short months', () {
      final b = bill('x', 100, BillFrequency.monthly, 31);
      expect(nextDueDate(b, DateTime(2027, 2, 10)), DateTime(2027, 2, 28));
    });
    test('monthly bill rolls into next year', () {
      final b = bill('x', 100, BillFrequency.monthly, 1);
      expect(nextDueDate(b, DateTime(2026, 12, 15)), DateTime(2027, 1, 1));
    });
    test('weekly bill', () {
      final b = bill('x', 100, BillFrequency.weekly, DateTime.monday);
      expect(nextDueDate(b, today), DateTime(2026, 12, 21));
    });
  });

  group('calendar', () {
    test('paydays in a month', () {
      expect(paydaysInMonth(profile, 2027, 1).map((d) => d.day), [1, 8, 15, 22, 29]);
      expect(paydaysInMonth(profile, 2026, 12).map((d) => d.day), [4, 11, 18, 25]);
    });
    test('bills in a month', () {
      expect(billDatesInMonth(bills[0], 2027, 2), [DateTime(2027, 2, 1)]);
      expect(billDatesInMonth(bills[5], 2027, 4), [DateTime(2027, 4, 1)]);
      expect(billDatesInMonth(bills[5], 2027, 5), isEmpty);
      final weekly = bill('x', 100, BillFrequency.weekly, DateTime.monday);
      expect(billDatesInMonth(weekly, 2026, 12).map((d) => d.day), [7, 14, 21, 28]);
    });
  });

  group('5-payday months', () {
    test('January 2027 has five Fridays', () {
      expect(nextFifthPayday(profile, today), DateTime(2027, 1, 29));
    });
    test('not for fortnightly pay', () {
      expect(nextFifthPayday(profile.copyWith(frequency: PayFrequency.fortnightly), today), isNull);
    });
  });

  group('helpers', () {
    test('parsePence', () {
      expect(parsePence('£1,234.5'), 123450);
      expect(parsePence('6.50'), 650);
      expect(parsePence('abc'), isNull);
      expect(parsePence(''), isNull);
    });
    test('formatPence', () {
      expect(formatPence(123456), '£1,234.56');
      expect(formatPence(5), '£0.05');
      expect(formatPence(-420), '−£4.20');
    });
    test('saved data round-trips', () {
      final d = AppData(
        profile: profile,
        bills: bills,
        payOverrides: {'2026-12-11': 1},
        balanceCheck: BalanceCheck(pence: 12345, at: DateTime(2026, 12, 15, 9)),
      );
      final back = AppData.fromJson(d.toJson());
      expect(back.bills.length, 6);
      expect(back.balanceCheck!.pence, 12345);
      expect(back.profile!.usualPayPence, 45000);
      expect(back.payOverrides['2026-12-11'], 1);
    });
  });
}
