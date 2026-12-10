import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../budget_engine.dart';
import '../debts.dart';
import '../format.dart';
import '../garden.dart';
import '../models.dart';
import '../savings.dart';
import '../theme.dart';
import '../widgets.dart';
import 'afford_screen.dart';
import 'balance_screen.dart';
import 'bill_sheet.dart';
import 'pay_calculator_screen.dart';
import 'paydays_screen.dart';
import 'quick_add_screen.dart';
import 'settings_screen.dart';

const categoryIcons = <String, IconData>{
  'Food': Icons.shopping_basket_rounded,
  'Transport': Icons.directions_bus_rounded,
  'Takeaway': Icons.lunch_dining_rounded,
  'Shopping': Icons.shopping_bag_rounded,
  'Fun': Icons.celebration_rounded,
  'Other': Icons.category_rounded,
};

IconData categoryIcon(String c) => categoryIcons[c] ?? Icons.category_rounded;

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onShowBills, required this.onShowSavings});
  final VoidCallback onShowBills;
  final VoidCallback onShowSavings;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final now = DateTime.now();
    final s = state.summary(now);
    final profile = state.profile;
    final word = profile.frequency.periodWord;
    final dueBills = billsDueBefore(budgetBills(state.data), now, s.period.nextPayday);
    final fifth = nextFifthPayday(profile, now);
    final spends = state.spendsThisPeriod();
    final feedTotal = state.feedNow.values.fold<int>(0, (a, v) => a + v);
    final needsFeeding = state.data.pots.isNotEmpty && feedTotal > 0 && !state.potsFedThisPeriod;
    final sweep = sweepWaiting(state.data, now);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(formatDay(now), style: body(14, color: AppColors.quiet, weight: FontWeight.w700)),
                  Text(_greeting(now), style: display(26)),
                ],
              ),
            ),
            _PaydayPill(daysLeft: s.daysLeft),
            const SizedBox(width: 8),
            RoundIconButton(
              icon: Icons.settings_rounded,
              label: 'Settings',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
            ),
          ],
        ),
        if (needsFeeding || sweep != null) ...[
          const SizedBox(height: 12),
          ChunkyCard(
            color: AppColors.yellow,
            radius: 18,
            shadow: 3,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            onTap: onShowSavings,
            semanticLabel: 'Go to savings',
            child: Row(
              children: [
                const Sunflower(progress: 0.6, size: 34),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    needsFeeding
                        ? 'Payday! Time to feed your pots (${formatPence(feedTotal)})'
                        : 'You had ${formatPence(sweep!)} left last $word. Sweep it into a pot?',
                    style: body(15, weight: FontWeight.w800),
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.ink),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        _SafeToSpendCard(summary: s, periodWord: word),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _ActionTile(
                colour: AppColors.yellow,
                icon: Icons.shopping_cart_checkout_rounded,
                label: 'Can I afford it?',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AffordScreen())),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ActionTile(
                colour: AppColors.sky,
                icon: Icons.add_circle_outline_rounded,
                label: 'Add spending',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuickAddScreen())),
              ),
            ),
          ],
        ),
        if (fifth != null) ...[
          const SizedBox(height: 18),
          ChunkyCard(
            color: AppColors.pinkSoft,
            radius: 18,
            shadow: 0,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                const Icon(Icons.star_rounded, color: AppColors.ink, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${monthLong(fifth.month)} has 5 paydays! The extra one (${formatDay(fifth)}) tops up your bill pot for the 4-payday months.',
                    style: body(14, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        if (s.fromBalance)
          _BalanceRow(summary: s)
        else ...[
          _PayRow(summary: s, periodWord: word),
          const SizedBox(height: 10),
          ChunkyCard(
            color: AppColors.lilac,
            radius: 16,
            shadow: 0,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            onTap: () => _openBalance(context),
            semanticLabel: 'Check in with your bank balance',
            child: Row(
              children: [
                const Icon(Icons.account_balance_rounded, color: AppColors.ink),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Check in with your bank balance', style: body(15, weight: FontWeight.w800)),
                      Text('Started mid-week? Use what you actually have.',
                          style: body(13, color: AppColors.quiet, weight: FontWeight.w600)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.ink),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        ChunkyCard(
          color: AppColors.mint,
          radius: 16,
          shadow: 0,
          padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PaydaysScreen())),
          semanticLabel: 'Paydays: plan what each payday will be',
          child: Row(
            children: [
              const Icon(Icons.calendar_month_rounded, color: AppColors.ink),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Next payday ${formatDay(s.period.nextPayday)}', style: body(15, weight: FontWeight.w800)),
                    Text('${formatPence(payForPeriod(state.data, s.period.nextPayday))} · tap to change any payday',
                        style: body(13, color: AppColors.quiet, weight: FontWeight.w600)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.ink),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SectionHeader('Bills before payday', action: 'All bills', onAction: onShowBills),
        const SizedBox(height: 4),
        if (dueBills.isEmpty)
          Text('Nothing due before payday. Lovely.', style: body(15, color: AppColors.quiet))
        else
          for (final d in dueBills) ...[
            ChunkyCard(
              radius: 16,
              shadow: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  IconBadge(icon: billIcon(d.bill), color: billColour(d.bill), size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(d.bill.name, style: body(15, weight: FontWeight.w800)),
                        Text('${weekdayShort(d.date.weekday)} ${d.date.day} · already covered',
                            style: body(13, color: AppColors.quiet, weight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  Text(formatPence(d.bill.amountPence), style: display(17, weight: FontWeight.w600)),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        const SizedBox(height: 10),
        SectionHeader('Spent this $word', action: spends.isEmpty ? null : formatPence(s.spentPence)),
        const SizedBox(height: 4),
        if (spends.isEmpty)
          Text('Nothing yet. Tap the pink + when you spend.', style: body(15, color: AppColors.quiet))
        else
          for (final sp in spends) ...[
            _SpendRow(spend: sp),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  void _openBalance(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BalanceScreen()));

  String _greeting(DateTime now) {
    if (now.hour < 12) return 'Morning!';
    if (now.hour < 18) return 'Hey there!';
    return 'Evening!';
  }
}

class _PaydayPill extends StatelessWidget {
  const _PaydayPill({required this.daysLeft});
  final int daysLeft;

  @override
  Widget build(BuildContext context) {
    final text = daysLeft <= 1 ? 'Payday tomorrow!' : '$daysLeft days to payday';
    return ChunkyCard(
      color: AppColors.mint,
      radius: 999,
      shadow: 3,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Text(text, style: body(13, weight: FontWeight.w800)),
    );
  }
}

class _SafeToSpendCard extends StatelessWidget {
  const _SafeToSpendCard({required this.summary, required this.periodWord});
  final BudgetSummary summary;
  final String periodWord;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final safe = s.safeTodayPence;
    final (mood, message) = switch (s.status) {
      BudgetStatus.good => (CoinMood.happy, "You're on track. Nice one!"),
      BudgetStatus.tight => (CoinMood.unsure, 'Today is a bit over. Tomorrow is a fresh start.'),
      BudgetStatus.over => (CoinMood.thinking, 'Over this $periodWord. No stress, payday is coming.'),
    };
    final progress = s.spendablePence <= 0 ? 0.0 : s.leftPence / s.spendablePence;

    return ChunkyCard(
      color: AppColors.purple,
      radius: 26,
      shadow: 5,
      padding: EdgeInsets.zero,
      child: Stack(
        children: [
          Positioned(
            right: -30,
            top: -34,
            child: Container(
              width: 130,
              height: 130,
              decoration: const BoxDecoration(color: AppColors.pink, shape: BoxShape.circle),
            ),
          ),
          Positioned(
            right: 64,
            bottom: -40,
            child: Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(color: AppColors.yellow, shape: BoxShape.circle),
            ),
          ),
          Positioned(right: 14, top: 16, child: Coin(size: 74, mood: mood)),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Safe to spend today', style: body(15, color: AppColors.white, weight: FontWeight.w800)),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(right: 80),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(formatPence(safe < 0 ? 0 : safe),
                        style: display(62, color: AppColors.white).copyWith(height: 1)),
                  ),
                ),
                const SizedBox(height: 16),
                ChunkyProgress(value: progress),
                const SizedBox(height: 10),
                Text(
                  s.leftPence < 0
                      ? '${formatPence(-s.leftPence)} over this $periodWord'
                      : s.fromBalance
                          ? '${formatPence(s.leftPence)} left until payday, from your bank balance'
                          : '${formatPence(s.leftPence)} left this $periodWord of ${formatPence(s.spendablePence)}',
                  style: body(14, color: AppColors.white),
                ),
                const SizedBox(height: 4),
                Text(message, style: body(14, color: AppColors.white, weight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.colour, required this.icon, required this.label, required this.onTap});
  final Color colour;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChunkyCard(
      color: colour,
      radius: 20,
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      semanticLabel: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.ink, size: 28),
          const SizedBox(height: 6),
          Text(label, style: display(17, weight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// "This week's pay £450.00 · Edit"
class _PayRow extends StatelessWidget {
  const _PayRow({required this.summary, required this.periodWord});
  final BudgetSummary summary;
  final String periodWord;

  Future<void> _edit(BuildContext context) async {
    final state = context.read<AppState>();
    final ctrl = TextEditingController(text: penceToInput(summary.payPence));
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("This $periodWord's pay", style: display(24)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Got overtime, or a short week? Pop in what actually landed.',
                style: body(15, color: AppColors.quiet, weight: FontWeight.w600, height: 1.4)),
            const SizedBox(height: 14),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              style: display(24, weight: FontWeight.w600),
              decoration: const InputDecoration(prefixText: '£ '),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PayCalculatorScreen()));
              },
              icon: const Icon(Icons.calculate_rounded, color: AppColors.purple),
              label: Text('Work it out from my hours', style: body(15, color: AppColors.purple, weight: FontWeight.w800)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(state.profile.usualPayPence),
            child: Text('Use usual pay', style: body(15, color: AppColors.quiet, weight: FontWeight.w800)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(parsePence(ctrl.text)),
            child: Text('Save', style: body(16, color: AppColors.purple, weight: FontWeight.w800)),
          ),
        ],
      ),
    );
    // The controller isn't disposed here: the dialog may still be animating
    // closed and using it. It is small and gets garbage collected.
    if (result != null && result >= 0) state.setPayForCurrentPeriod(result);
  }

  @override
  Widget build(BuildContext context) {
    return ChunkyCard(
      color: AppColors.white,
      radius: 16,
      shadow: 0,
      padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
      onTap: () => _edit(context),
      semanticLabel: "Edit this $periodWord's pay",
      child: Row(
        children: [
          const Icon(Icons.payments_rounded, color: AppColors.purple),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(TextSpan(children: [
              TextSpan(text: "This $periodWord's pay  ", style: body(15, color: AppColors.quiet)),
              TextSpan(text: formatPence(summary.payPence), style: display(18, weight: FontWeight.w600)),
            ])),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Text('Edit', style: body(14, color: AppColors.purple, weight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}

/// Shown instead of the pay row once the user has checked in with their balance:
/// what's in the bank, what bills need, and what's yours to spend.
class _BalanceRow extends StatelessWidget {
  const _BalanceRow({required this.summary});
  final BudgetSummary summary;

  @override
  Widget build(BuildContext context) {
    final b = summary.balance!;
    final needed = summary.billsSetAsidePence;
    final free = summary.spendablePence;
    return ChunkyCard(
      color: AppColors.white,
      radius: 18,
      shadow: 0,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BalanceScreen())),
      semanticLabel: 'Bank balance breakdown. Tap to see each bill or update it',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.account_balance_rounded, color: AppColors.purple),
              const SizedBox(width: 8),
              Expanded(child: Text('Your bank balance', style: body(15, weight: FontWeight.w800))),
              Text('Update', style: body(14, color: AppColors.purple, weight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 8),
          _line('In the bank', formatPence(b.pence)),
          _line('Needed for bills', '− ${formatPence(needed)}'),
          if (summary.savingsPence > 0) _line('Savings', '− ${formatPence(summary.savingsPence)}'),
          const Divider(color: AppColors.ink, thickness: 1.5, height: 14),
          free >= 0
              ? _line('Yours to spend until payday', formatPence(free), strong: true)
              : _line('Short by', formatPence(-free), strong: true),
          const SizedBox(height: 4),
          Text('Checked ${formatDay(b.at)} · tap to see each bill',
              style: body(12, color: AppColors.quiet, weight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _line(String label, String value, {bool strong = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Expanded(child: Text(label, style: body(strong ? 15 : 14, weight: strong ? FontWeight.w800 : FontWeight.w600))),
            Text(value, style: strong ? display(19, weight: FontWeight.w600) : body(15, weight: FontWeight.w800)),
          ],
        ),
      );
}

class _SpendRow extends StatelessWidget {
  const _SpendRow({required this.spend});
  final Spend spend;

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    return Dismissible(
      key: ValueKey(spend.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(color: AppColors.peach, borderRadius: BorderRadius.circular(16)),
        child: const Icon(Icons.delete_rounded, color: AppColors.ink),
      ),
      onDismissed: (_) {
        state.deleteSpend(spend.id);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text('Removed ${formatPence(spend.amountPence)} ${spend.category}'),
            action: SnackBarAction(label: 'Undo', textColor: AppColors.yellow, onPressed: () => state.restoreSpend(spend)),
          ));
      },
      child: ChunkyCard(
        radius: 16,
        shadow: 0,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: [
            IconBadge(icon: categoryIcon(spend.category), color: categoryColour(spend.category), size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(spend.category, style: body(15, weight: FontWeight.w800)),
                  Text('${formatDay(spend.date)} · ${spend.method == PayMethod.cash ? 'Cash' : 'Card'}',
                      style: body(13, color: AppColors.quiet, weight: FontWeight.w600)),
                ],
              ),
            ),
            Text(formatPence(spend.amountPence), style: display(17, weight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
