import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'budget_engine.dart';
import 'models.dart';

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
