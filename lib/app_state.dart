import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'budget_engine.dart';
import 'models.dart';
import 'savings.dart';

/// Holds everything the app knows and saves it on the phone after each change.
class AppState extends ChangeNotifier {
  static const _storageKey = 'app_data_v1';
  final _random = Random();

  AppData data = AppData();
  SharedPreferences? _prefs;

  bool get isSetUp => data.profile != null;
  PayProfile get profile => data.profile!;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_storageKey);
    if (raw != null) {
      try {
        data = AppData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (e) {
        debugPrint('Could not read saved data: $e');
      }
    }
    // Running totals count from the day the app was first used.
    if (data.profile != null && data.startedAt == null) {
      data.startedAt = DateTime.now();
      _changed();
    }
    if (data.profile != null) closeFinishedPeriods();
    notifyListeners();
  }

  void _changed() {
    notifyListeners();
    _prefs?.setString(_storageKey, jsonEncode(data.toJson()));
  }

  String newId() => '${DateTime.now().microsecondsSinceEpoch}-${_random.nextInt(1 << 32)}';

  BudgetSummary summary([DateTime? now]) => summarise(data, now ?? DateTime.now());

  // --- Setup and pay ---

  void saveProfile(PayProfile p) {
    data.profile = p;
    data.startedAt ??= DateTime.now();
    _changed();
  }

  void setPayForCurrentPeriod(int pence) => setPayForPayday(summary().period.start, pence);

  /// Pay for one particular payday (past or future). The usual amount clears it.
  void setPayForPayday(DateTime payday, int pence) {
    final key = dateKey(payday);
    if (pence == profile.usualPayPence) {
      data.payOverrides.remove(key);
    } else {
      data.payOverrides[key] = pence;
    }
    _changed();
  }

  // --- Bank balance check-in ---

  void setBalance(int pence) {
    data.balanceCheck = BalanceCheck(pence: pence, at: DateTime.now());
    _changed();
  }

  void clearBalance() {
    data.balanceCheck = null;
    _changed();
  }

  // --- Pay calculator ---

  void savePayCalc(PayCalcSettings settings) {
    data.payCalc = settings;
    _changed();
  }

  void setUsualPay(int pence) {
    data.profile = profile.copyWith(usualPayPence: pence);
    _changed();
  }

  // --- Debts ---

  void saveDebt(Debt debt) {
    final i = data.debts.indexWhere((d) => d.id == debt.id);
    if (i >= 0) {
      data.debts[i] = debt;
    } else {
      data.debts.add(debt);
    }
    _changed();
  }

  void deleteDebt(String id) {
    data.debts.removeWhere((d) => d.id == id);
    _changed();
  }

  void addDebtPayment(String debtId, int pence) {
    final d = data.debts.firstWhere((d) => d.id == debtId);
    d.payments.add(DebtPayment(id: newId(), pence: pence, date: DateTime.now()));
    _changed();
  }

  void removeDebtPayment(String debtId, String paymentId) {
    final d = data.debts.firstWhere((d) => d.id == debtId);
    d.payments.removeWhere((p) => p.id == paymentId);
    _changed();
  }

  // --- Savings game ---

  int get _weeks => profile.frequency.days ~/ 7;
  String get _currentKey => periodKey(summary().period.start);

  bool get potsFedThisPeriod =>
      data.game.fedPeriods.contains(_currentKey) || data.game.skippedPeriods.contains(_currentKey);

  /// What feeding the pots now would put in each.
  Map<String, int> get feedNow => feedAmounts(data, _weeks);

  void savePot(SavingsPot pot) {
    final i = data.pots.indexWhere((p) => p.id == pot.id);
    if (i >= 0) {
      data.pots[i] = pot;
    } else {
      data.pots.add(pot);
    }
    _changed();
  }

  void deletePot(String id) {
    data.pots.removeWhere((p) => p.id == id);
    _changed();
  }

  void addToPot(String potId, int pence, DepositKind kind) {
    final pot = data.pots.firstWhere((p) => p.id == potId);
    pot.deposits.add(PotDeposit(id: newId(), pence: pence, date: DateTime.now(), kind: kind));
    _changed();
  }

  void removeDeposit(String potId, String depositId) {
    final pot = data.pots.firstWhere((p) => p.id == potId);
    pot.deposits.removeWhere((d) => d.id == depositId);
    _changed();
  }

  /// Puts each pot's weekly amount in for this payday. Returns the total.
  int feedPots() {
    final amounts = feedNow;
    var total = 0;
    final now = DateTime.now();
    for (final entry in amounts.entries) {
      final pot = data.pots.firstWhere((p) => p.id == entry.key);
      pot.deposits.add(PotDeposit(id: newId(), pence: entry.value, date: now, kind: DepositKind.feed));
      total += entry.value;
    }
    data.game.fedPeriods.add(_currentKey);
    data.game.skippedPeriods.remove(_currentKey);
    _changed();
    return total;
  }

  void skipFeeding() {
    data.game.skippedPeriods.add(_currentKey);
    _changed();
  }

  String get _previousKey => periodKey(previousPeriod(profile, DateTime.now()).start);

  void sweepLeftover(String potId, int pence) {
    final pot = data.pots.firstWhere((p) => p.id == potId);
    pot.deposits.add(PotDeposit(id: newId(), pence: pence, date: DateTime.now(), kind: DepositKind.sweep));
    data.game.sweptPeriods.add(_previousKey);
    _changed();
  }

  void dismissSweep() {
    data.game.sweptPeriods.add(_previousKey);
    _changed();
  }

  void startChallenge(String id) {
    data.game.challenge = ActiveChallenge(id: id, periodKey: _currentKey);
    _changed();
  }

  /// The challenge picked for this pay period, if any.
  ActiveChallenge? get currentChallenge {
    final c = data.game.challenge;
    return c != null && c.periodKey == _currentKey ? c : null;
  }

  /// Records how each finished pay period ended, and settles last week's
  /// challenge if it was decided at the end of the week.
  void closeFinishedPeriods([DateTime? now]) {
    final at = now ?? DateTime.now();
    var changed = false;
    for (final p in unrecordedPeriods(data, at)) {
      data.game.periodResults[periodKey(p.start)] = leftAtEndOf(data, p);
      changed = true;
    }
    final c = data.game.challenge;
    if (c != null && !c.done && c.periodKey != periodKey(periodFor(profile, at).start)) {
      final p = periodFor(profile, DateTime.parse(c.periodKey));
      if (challengeProgress(data, c.id, p, p.nextPayday).done) {
        data.game.challenge = ActiveChallenge(id: c.id, periodKey: c.periodKey, done: true);
        data.game.challengesDone++;
        changed = true;
      }
    }
    if (changed) _changed();
  }

  /// If this week's challenge has just been completed, records it and returns its title.
  String? checkChallenge() {
    final c = currentChallenge;
    if (c == null || c.done) return null;
    final period = summary().period;
    if (!challengeProgress(data, c.id, period, DateTime.now()).done) return null;
    data.game.challenge = ActiveChallenge(id: c.id, periodKey: c.periodKey, done: true);
    data.game.challengesDone++;
    _changed();
    return challengeInfo(c.id).title;
  }

  /// Badges earned since the last check (saved as earned).
  List<BadgeInfo> checkBadges() {
    final now = DateTime.now();
    final earned = qualifyingBadges(data, now).where((id) => !data.game.badges.containsKey(id)).toList();
    if (earned.isEmpty) return const [];
    for (final id in earned) {
      data.game.badges[id] = dateKey(now);
    }
    _changed();
    return badgeList.where((b) => earned.contains(b.id)).toList();
  }

  // --- Bills ---

  void saveBill(Bill bill) {
    final i = data.bills.indexWhere((b) => b.id == bill.id);
    if (i >= 0) {
      data.bills[i] = bill;
    } else {
      data.bills.add(bill);
    }
    _changed();
  }

  void deleteBill(String id) {
    data.bills.removeWhere((b) => b.id == id);
    _changed();
  }

  // --- Spending ---

  Spend addSpend(int pence, String category, PayMethod method) {
    final s = Spend(
      id: newId(),
      amountPence: pence,
      category: category,
      method: method,
      date: DateTime.now(),
    );
    data.spends.add(s);
    _changed();
    return s;
  }

  void restoreSpend(Spend s) {
    data.spends.add(s);
    _changed();
  }

  void deleteSpend(String id) {
    data.spends.removeWhere((s) => s.id == id);
    _changed();
  }

  /// Spending in the current pay period, newest first.
  List<Spend> spendsThisPeriod() {
    final period = summary().period;
    final list = data.spends.where((s) => period.contains(s.date)).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  // --- Backup ---

  String exportBackup() => jsonEncode(data.toJson());

  /// Replaces everything with a backup. Returns false if the text isn't a valid backup.
  bool importBackup(String text) {
    try {
      final restored = AppData.fromJson(jsonDecode(text.trim()) as Map<String, dynamic>);
      data = restored;
      _changed();
      return true;
    } catch (_) {
      return false;
    }
  }

  void resetAll() {
    data = AppData();
    _changed();
  }
}
