// Data the app stores on the phone. Money is always whole pence (int)
// so sums never pick up floating-point rounding errors.

enum PayFrequency { weekly, fortnightly, fourWeekly }

extension PayFrequencyInfo on PayFrequency {
  int get days => switch (this) {
        PayFrequency.weekly => 7,
        PayFrequency.fortnightly => 14,
        PayFrequency.fourWeekly => 28,
      };

  String get label => switch (this) {
        PayFrequency.weekly => 'Weekly',
        PayFrequency.fortnightly => 'Fortnightly',
        PayFrequency.fourWeekly => '4-weekly',
      };

  /// "week", "fortnight" or "4 weeks" – used in sentences like "left this week".
  String get periodWord => switch (this) {
        PayFrequency.weekly => 'week',
        PayFrequency.fortnightly => 'fortnight',
        PayFrequency.fourWeekly => 'pay period',
      };
}

enum BillFrequency { weekly, monthly, yearly }

extension BillFrequencyInfo on BillFrequency {
  String get label => switch (this) {
        BillFrequency.weekly => 'Weekly',
        BillFrequency.monthly => 'Monthly',
        BillFrequency.yearly => 'Yearly',
      };

  String get per => switch (this) {
        BillFrequency.weekly => 'a week',
        BillFrequency.monthly => 'a month',
        BillFrequency.yearly => 'a year',
      };
}

enum PayMethod { card, cash }

class PayProfile {
  const PayProfile({
    required this.frequency,
    required this.anchorPayday,
    required this.usualPayPence,
    this.payVaries = false,
    this.weeklySavingsPence = 0,
  });

  final PayFrequency frequency;

  /// Any known payday. All other paydays are this date plus/minus
  /// whole pay periods.
  final DateTime anchorPayday;
  final int usualPayPence;
  final bool payVaries;
  final int weeklySavingsPence;

  PayProfile copyWith({
    PayFrequency? frequency,
    DateTime? anchorPayday,
    int? usualPayPence,
    bool? payVaries,
    int? weeklySavingsPence,
  }) =>
      PayProfile(
        frequency: frequency ?? this.frequency,
        anchorPayday: anchorPayday ?? this.anchorPayday,
        usualPayPence: usualPayPence ?? this.usualPayPence,
        payVaries: payVaries ?? this.payVaries,
        weeklySavingsPence: weeklySavingsPence ?? this.weeklySavingsPence,
      );

  Map<String, dynamic> toJson() => {
        'frequency': frequency.name,
        'anchorPayday': _dateKey(anchorPayday),
        'usualPayPence': usualPayPence,
        'payVaries': payVaries,
        'weeklySavingsPence': weeklySavingsPence,
      };

  factory PayProfile.fromJson(Map<String, dynamic> j) => PayProfile(
        frequency: PayFrequency.values.byName(j['frequency'] as String),
        anchorPayday: DateTime.parse(j['anchorPayday'] as String),
        usualPayPence: j['usualPayPence'] as int,
        payVaries: j['payVaries'] as bool? ?? false,
        weeklySavingsPence: j['weeklySavingsPence'] as int? ?? 0,
      );
}

class Bill {
  const Bill({
    required this.id,
    required this.name,
    required this.amountPence,
    required this.frequency,
    required this.dueDay,
    this.dueMonth = 1,
    this.colorIndex = 0,
  });

  final String id;
  final String name;
  final int amountPence;
  final BillFrequency frequency;

  /// Monthly / yearly: day of the month (1–31).
  /// Weekly: day of the week (1 = Monday … 7 = Sunday).
  final int dueDay;

  /// Yearly bills only: month 1–12.
  final int dueMonth;
  final int colorIndex;

  Bill copyWith({
    String? name,
    int? amountPence,
    BillFrequency? frequency,
    int? dueDay,
    int? dueMonth,
    int? colorIndex,
  }) =>
      Bill(
        id: id,
        name: name ?? this.name,
        amountPence: amountPence ?? this.amountPence,
        frequency: frequency ?? this.frequency,
        dueDay: dueDay ?? this.dueDay,
        dueMonth: dueMonth ?? this.dueMonth,
        colorIndex: colorIndex ?? this.colorIndex,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'amountPence': amountPence,
        'frequency': frequency.name,
        'dueDay': dueDay,
        'dueMonth': dueMonth,
        'colorIndex': colorIndex,
      };

  factory Bill.fromJson(Map<String, dynamic> j) => Bill(
        id: j['id'] as String,
        name: j['name'] as String,
        amountPence: j['amountPence'] as int,
        frequency: BillFrequency.values.byName(j['frequency'] as String),
        dueDay: j['dueDay'] as int,
        dueMonth: j['dueMonth'] as int? ?? 1,
        colorIndex: j['colorIndex'] as int? ?? 0,
      );
}

class Spend {
  const Spend({
    required this.id,
    required this.amountPence,
    required this.category,
    required this.method,
    required this.date,
  });

  final String id;
  final int amountPence;
  final String category;
  final PayMethod method;
  final DateTime date;

  Map<String, dynamic> toJson() => {
        'id': id,
        'amountPence': amountPence,
        'category': category,
        'method': method.name,
        'date': date.toIso8601String(),
      };

  factory Spend.fromJson(Map<String, dynamic> j) => Spend(
        id: j['id'] as String,
        amountPence: j['amountPence'] as int,
        category: j['category'] as String,
        method: PayMethod.values.byName(j['method'] as String),
        date: DateTime.parse(j['date'] as String),
      );
}

/// "This is what's in my bank right now", entered by the user.
/// Used until the next payday instead of assuming the full pay is there.
class BalanceCheck {
  const BalanceCheck({required this.pence, required this.at});
  final int pence;
  final DateTime at;

  Map<String, dynamic> toJson() => {'pence': pence, 'at': at.toIso8601String()};

  factory BalanceCheck.fromJson(Map<String, dynamic> j) =>
      BalanceCheck(pence: j['pence'] as int, at: DateTime.parse(j['at'] as String));
}

class DebtPayment {
  const DebtPayment({required this.id, required this.pence, required this.date});
  final String id;
  final int pence;
  final DateTime date;

  Map<String, dynamic> toJson() => {'id': id, 'pence': pence, 'date': date.toIso8601String()};

  factory DebtPayment.fromJson(Map<String, dynamic> j) => DebtPayment(
        id: j['id'] as String,
        pence: j['pence'] as int,
        date: DateTime.parse(j['date'] as String),
      );
}

/// Something owed: a card, loan, catalogue, family member…
class Debt {
  Debt({
    required this.id,
    required this.name,
    required this.startPence,
    required this.balancePence,
    required this.balanceAt,
    required this.paymentPence,
    required this.frequency,
    required this.dueDay,
    this.aprPercent = 0,
    this.colorIndex = 0,
    List<DebtPayment>? payments,
  }) : payments = payments ?? [];

  final String id;
  final String name;

  /// What was owed when it was first added (for the progress bar).
  final int startPence;

  /// The latest known balance and when it was known. Payments logged after
  /// [balanceAt] come off it.
  final int balancePence;
  final DateTime balanceAt;

  /// The regular payment and how often (weekly or monthly) / which day.
  final int paymentPence;
  final BillFrequency frequency;
  final int dueDay;

  /// Interest rate, only used to estimate the payoff date. 0 = none.
  final double aprPercent;
  final int colorIndex;
  final List<DebtPayment> payments;

  Debt copyWith({
    String? name,
    int? startPence,
    int? balancePence,
    DateTime? balanceAt,
    int? paymentPence,
    BillFrequency? frequency,
    int? dueDay,
    double? aprPercent,
    int? colorIndex,
  }) =>
      Debt(
        id: id,
        name: name ?? this.name,
        startPence: startPence ?? this.startPence,
        balancePence: balancePence ?? this.balancePence,
        balanceAt: balanceAt ?? this.balanceAt,
        paymentPence: paymentPence ?? this.paymentPence,
        frequency: frequency ?? this.frequency,
        dueDay: dueDay ?? this.dueDay,
        aprPercent: aprPercent ?? this.aprPercent,
        colorIndex: colorIndex ?? this.colorIndex,
        payments: payments,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'startPence': startPence,
        'balancePence': balancePence,
        'balanceAt': balanceAt.toIso8601String(),
        'paymentPence': paymentPence,
        'frequency': frequency.name,
        'dueDay': dueDay,
        'aprPercent': aprPercent,
        'colorIndex': colorIndex,
        'payments': payments.map((p) => p.toJson()).toList(),
      };

  factory Debt.fromJson(Map<String, dynamic> j) => Debt(
        id: j['id'] as String,
        name: j['name'] as String,
        startPence: j['startPence'] as int,
        balancePence: j['balancePence'] as int,
        balanceAt: DateTime.parse(j['balanceAt'] as String),
        paymentPence: j['paymentPence'] as int,
        frequency: BillFrequency.values.byName(j['frequency'] as String),
        dueDay: j['dueDay'] as int,
        aprPercent: (j['aprPercent'] as num? ?? 0).toDouble(),
        colorIndex: j['colorIndex'] as int? ?? 0,
        payments: (j['payments'] as List? ?? [])
            .map((e) => DebtPayment.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

enum StudentLoanPlan { none, plan1, plan2, plan4, plan5, postgrad }

extension StudentLoanPlanInfo on StudentLoanPlan {
  String get label => switch (this) {
        StudentLoanPlan.none => 'None',
        StudentLoanPlan.plan1 => 'Plan 1',
        StudentLoanPlan.plan2 => 'Plan 2',
        StudentLoanPlan.plan4 => 'Plan 4',
        StudentLoanPlan.plan5 => 'Plan 5',
        StudentLoanPlan.postgrad => 'Postgrad',
      };
}

/// Remembered answers for the take-home pay calculator.
class PayCalcSettings {
  const PayCalcSettings({
    this.hourlyRatePence = 0,
    this.usualHours = 0,
    this.overtimeMultiplier = 1.5,
    this.taxCode = '1257L',
    this.scotland = false,
    this.pensionPercent = 5,
    this.studentLoans = const [],
  });

  final int hourlyRatePence;
  final double usualHours;
  final double overtimeMultiplier;
  final String taxCode;
  final bool scotland;
  final double pensionPercent;
  final List<StudentLoanPlan> studentLoans;

  Map<String, dynamic> toJson() => {
        'hourlyRatePence': hourlyRatePence,
        'usualHours': usualHours,
        'overtimeMultiplier': overtimeMultiplier,
        'taxCode': taxCode,
        'scotland': scotland,
        'pensionPercent': pensionPercent,
        'studentLoans': studentLoans.map((p) => p.name).toList(),
      };

  factory PayCalcSettings.fromJson(Map<String, dynamic> j) => PayCalcSettings(
        hourlyRatePence: j['hourlyRatePence'] as int? ?? 0,
        usualHours: (j['usualHours'] as num? ?? 0).toDouble(),
        overtimeMultiplier: (j['overtimeMultiplier'] as num? ?? 1.5).toDouble(),
        taxCode: j['taxCode'] as String? ?? '1257L',
        scotland: j['scotland'] as bool? ?? false,
        pensionPercent: (j['pensionPercent'] as num? ?? 5).toDouble(),
        studentLoans: (j['studentLoans'] as List? ?? [])
            .map((e) => StudentLoanPlan.values.byName(e as String))
            .toList(),
      );
}

enum DepositKind { feed, sweep, extra, withdraw }

class PotDeposit {
  const PotDeposit({required this.id, required this.pence, required this.date, required this.kind});
  final String id;

  /// Positive in, negative out (withdrawals).
  final int pence;
  final DateTime date;
  final DepositKind kind;

  Map<String, dynamic> toJson() => {'id': id, 'pence': pence, 'date': date.toIso8601String(), 'kind': kind.name};

  factory PotDeposit.fromJson(Map<String, dynamic> j) => PotDeposit(
        id: j['id'] as String,
        pence: j['pence'] as int,
        date: DateTime.parse(j['date'] as String),
        kind: DepositKind.values.byName(j['kind'] as String),
      );
}

/// A savings goal: shown as a sunflower that grows as it fills.
class SavingsPot {
  SavingsPot({
    required this.id,
    required this.name,
    required this.weeklyPence,
    this.targetPence = 0,
    this.targetDate,
    this.colorIndex = 0,
    List<PotDeposit>? deposits,
  }) : deposits = deposits ?? [];

  final String id;
  final String name;

  /// Put in each week (fed on payday). 0 = only when you choose.
  final int weeklyPence;

  /// 0 = no target.
  final int targetPence;
  final DateTime? targetDate;
  final int colorIndex;
  final List<PotDeposit> deposits;

  SavingsPot copyWith({String? name, int? weeklyPence, int? targetPence, DateTime? targetDate, bool clearDate = false, int? colorIndex}) =>
      SavingsPot(
        id: id,
        name: name ?? this.name,
        weeklyPence: weeklyPence ?? this.weeklyPence,
        targetPence: targetPence ?? this.targetPence,
        targetDate: clearDate ? null : (targetDate ?? this.targetDate),
        colorIndex: colorIndex ?? this.colorIndex,
        deposits: deposits,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'weeklyPence': weeklyPence,
        'targetPence': targetPence,
        'targetDate': targetDate?.toIso8601String(),
        'colorIndex': colorIndex,
        'deposits': deposits.map((d) => d.toJson()).toList(),
      };

  factory SavingsPot.fromJson(Map<String, dynamic> j) => SavingsPot(
        id: j['id'] as String,
        name: j['name'] as String,
        weeklyPence: j['weeklyPence'] as int? ?? 0,
        targetPence: j['targetPence'] as int? ?? 0,
        targetDate: j['targetDate'] == null ? null : DateTime.parse(j['targetDate'] as String),
        colorIndex: j['colorIndex'] as int? ?? 0,
        deposits: (j['deposits'] as List? ?? []).map((e) => PotDeposit.fromJson(e as Map<String, dynamic>)).toList(),
      );
}

/// This week's chosen challenge.
class ActiveChallenge {
  const ActiveChallenge({required this.id, required this.periodKey, this.done = false});
  final String id;
  final String periodKey;
  final bool done;

  Map<String, dynamic> toJson() => {'id': id, 'periodKey': periodKey, 'done': done};
  factory ActiveChallenge.fromJson(Map<String, dynamic> j) =>
      ActiveChallenge(id: j['id'] as String, periodKey: j['periodKey'] as String, done: j['done'] as bool? ?? false);
}

/// Progress for the savings game. Period keys are the pay period's start date.
class GameState {
  GameState({
    Set<String>? fedPeriods,
    Set<String>? skippedPeriods,
    Set<String>? sweptPeriods,
    Map<String, int>? periodResults,
    Map<String, String>? badges,
    this.challenge,
    this.challengesDone = 0,
  })  : fedPeriods = fedPeriods ?? {},
        skippedPeriods = skippedPeriods ?? {},
        sweptPeriods = sweptPeriods ?? {},
        periodResults = periodResults ?? {},
        badges = badges ?? {};

  /// Paydays where the pots were fed.
  final Set<String> fedPeriods;

  /// Paydays the user chose to skip feeding.
  final Set<String> skippedPeriods;

  /// Pay periods whose leftover has been swept (or declined).
  final Set<String> sweptPeriods;

  /// Money left (or over, if negative) at the end of each finished pay period.
  final Map<String, int> periodResults;

  /// Badge id → date earned (yyyy-mm-dd).
  final Map<String, String> badges;
  ActiveChallenge? challenge;
  int challengesDone;

  Map<String, dynamic> toJson() => {
        'fedPeriods': fedPeriods.toList(),
        'skippedPeriods': skippedPeriods.toList(),
        'sweptPeriods': sweptPeriods.toList(),
        'periodResults': periodResults,
        'badges': badges,
        'challenge': challenge?.toJson(),
        'challengesDone': challengesDone,
      };

  factory GameState.fromJson(Map<String, dynamic> j) => GameState(
        fedPeriods: (j['fedPeriods'] as List? ?? []).map((e) => e as String).toSet(),
        skippedPeriods: (j['skippedPeriods'] as List? ?? []).map((e) => e as String).toSet(),
        sweptPeriods: (j['sweptPeriods'] as List? ?? []).map((e) => e as String).toSet(),
        periodResults: (j['periodResults'] as Map? ?? {}).map((k, v) => MapEntry(k as String, v as int)),
        badges: (j['badges'] as Map? ?? {}).map((k, v) => MapEntry(k as String, v as String)),
        challenge: j['challenge'] == null ? null : ActiveChallenge.fromJson(j['challenge'] as Map<String, dynamic>),
        challengesDone: j['challengesDone'] as int? ?? 0,
      );
}

class AppData {
  AppData({
    this.profile,
    List<Bill>? bills,
    List<Spend>? spends,
    Map<String, int>? payOverrides,
    this.balanceCheck,
    List<Debt>? debts,
    this.payCalc = const PayCalcSettings(),
    this.startedAt,
    List<SavingsPot>? pots,
    GameState? game,
  })  : bills = bills ?? [],
        spends = spends ?? [],
        payOverrides = payOverrides ?? {},
        debts = debts ?? [],
        pots = pots ?? [],
        game = game ?? GameState();

  PayProfile? profile;
  BalanceCheck? balanceCheck;
  final List<Bill> bills;
  final List<Spend> spends;
  final List<Debt> debts;
  PayCalcSettings payCalc;

  /// When the user started using the app (running totals count from here).
  DateTime? startedAt;
  final List<SavingsPot> pots;
  final GameState game;

  /// Pay actually received for a pay period, keyed by the period's start
  /// date (yyyy-mm-dd). Used when pay varies week to week.
  final Map<String, int> payOverrides;

  Map<String, dynamic> toJson() => {
        'version': 1,
        'profile': profile?.toJson(),
        'bills': bills.map((b) => b.toJson()).toList(),
        'spends': spends.map((s) => s.toJson()).toList(),
        'payOverrides': payOverrides,
        'balanceCheck': balanceCheck?.toJson(),
        'debts': debts.map((d) => d.toJson()).toList(),
        'payCalc': payCalc.toJson(),
        'startedAt': startedAt?.toIso8601String(),
        'pots': pots.map((p) => p.toJson()).toList(),
        'game': game.toJson(),
      };

  factory AppData.fromJson(Map<String, dynamic> j) => AppData(
        profile: j['profile'] == null
            ? null
            : PayProfile.fromJson(j['profile'] as Map<String, dynamic>),
        bills: (j['bills'] as List? ?? [])
            .map((e) => Bill.fromJson(e as Map<String, dynamic>))
            .toList(),
        spends: (j['spends'] as List? ?? [])
            .map((e) => Spend.fromJson(e as Map<String, dynamic>))
            .toList(),
        payOverrides: (j['payOverrides'] as Map? ?? {})
            .map((k, v) => MapEntry(k as String, v as int)),
        balanceCheck: j['balanceCheck'] == null
            ? null
            : BalanceCheck.fromJson(j['balanceCheck'] as Map<String, dynamic>),
        debts: (j['debts'] as List? ?? [])
            .map((e) => Debt.fromJson(e as Map<String, dynamic>))
            .toList(),
        payCalc: j['payCalc'] == null
            ? const PayCalcSettings()
            : PayCalcSettings.fromJson(j['payCalc'] as Map<String, dynamic>),
        startedAt: j['startedAt'] == null ? null : DateTime.parse(j['startedAt'] as String),
        pots: (j['pots'] as List? ?? []).map((e) => SavingsPot.fromJson(e as Map<String, dynamic>)).toList(),
        game: j['game'] == null ? null : GameState.fromJson(j['game'] as Map<String, dynamic>),
      );
}

String _dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// yyyy-mm-dd for a date, ignoring the time of day.
String dateKey(DateTime d) => _dateKey(d);
