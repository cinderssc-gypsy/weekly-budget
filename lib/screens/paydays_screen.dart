import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../budget_engine.dart';
import '../debts.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'pay_calculator_screen.dart';
import '../savings.dart';

/// This payday and the next eight, each with its own pay. Change any of them
/// for overtime, short weeks or a new shift pattern.
class PaydaysScreen extends StatelessWidget {
  const PaydaysScreen({super.key});

  Future<void> _edit(BuildContext context, DateTime payday, int current) async {
    final state = context.read<AppState>();
    final ctrl = TextEditingController(text: penceToInput(current));
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Pay on ${formatDay(payday)}', style: display(24)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('What will land in your account that day?',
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
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => PayCalculatorScreen(payday: payday)));
              },
              icon: const Icon(Icons.calculate_rounded, color: AppColors.purple),
              label: Text('Work it out from my hours', style: body(15, color: AppColors.purple, weight: FontWeight.w800)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(state.profile.usualPayPence),
            child: Text('Usual pay', style: body(15, color: AppColors.quiet, weight: FontWeight.w800)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(parsePence(ctrl.text)),
            child: Text('Save', style: body(16, color: AppColors.purple, weight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (result != null && result >= 0) state.setPayForPayday(payday, result);
  }

  Future<void> _editUsual(BuildContext context) async {
    final state = context.read<AppState>();
    final ctrl = TextEditingController(text: penceToInput(state.profile.usualPayPence));
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Usual pay', style: display(24)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Used for every payday you haven\'t changed.',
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
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text('Cancel', style: body(15, color: AppColors.quiet))),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(parsePence(ctrl.text)),
            child: Text('Save', style: body(16, color: AppColors.purple, weight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (result != null && result > 0) state.setUsualPay(result);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final profile = state.profile;
    final now = DateTime.now();
    final period = periodFor(profile, now);
    final len = profile.frequency.days;
    final weeks = len ~/ 7;
    final share = weeklyBillsPence(budgetBills(state.data)) * weeks;
    final savings = weeklySavingsTotal(state.data) * weeks;
    final paydays = [for (var i = 0; i < 9; i++) addDays(period.start, i * len)];

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Row(
              children: [
                RoundIconButton(icon: Icons.arrow_back_rounded, label: 'Back', onTap: () => Navigator.of(context).pop()),
                const SizedBox(width: 12),
                Expanded(child: Text('Paydays', style: display(28))),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Hours change? Set what each payday will actually be. Bills, spending money and your bill plan all follow it.',
              style: body(15, color: AppColors.quiet, weight: FontWeight.w600, height: 1.45),
            ),
            const SizedBox(height: 16),
            ChunkyCard(
              color: AppColors.lilac,
              radius: 18,
              shadow: 0,
              onTap: () => _editUsual(context),
              semanticLabel: 'Change usual pay',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('Usual pay', style: body(15, weight: FontWeight.w800))),
                      Text(formatPence(profile.usualPayPence), style: display(20, weight: FontWeight.w600)),
                      const SizedBox(width: 8),
                      Text('Edit', style: body(14, color: AppColors.purple, weight: FontWeight.w800)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Each payday, ${formatPence(share)} goes to bills${savings > 0 ? ' and ${formatPence(savings)} to savings' : ''}.',
                    style: body(13, color: AppColors.quiet, weight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            for (var i = 0; i < paydays.length; i++) ...[
              _PaydayCard(
                date: paydays[i],
                isCurrent: i == 0,
                pay: payForPeriod(state.data, paydays[i]),
                changed: state.data.payOverrides.containsKey(dateKey(paydays[i])),
                share: share,
                savings: savings,
                onTap: () => _edit(context, paydays[i], payForPeriod(state.data, paydays[i])),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _PaydayCard extends StatelessWidget {
  const _PaydayCard({
    required this.date,
    required this.isCurrent,
    required this.pay,
    required this.changed,
    required this.share,
    required this.savings,
    required this.onTap,
  });

  final DateTime date;
  final bool isCurrent;
  final int pay;
  final bool changed;
  final int share;
  final int savings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final low = pay < share;
    final spending = pay - share - savings;
    return ChunkyCard(
      color: low ? AppColors.peach : (changed ? AppColors.mint : AppColors.white),
      radius: 18,
      shadow: isCurrent ? 4 : 0,
      onTap: onTap,
      semanticLabel: 'Pay on ${formatDay(date)}: ${formatPence(pay)}. Tap to change',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(isCurrent ? 'This payday' : formatDay(date), style: body(15, weight: FontWeight.w800)),
                    Text(
                      isCurrent ? formatDay(date) : (changed ? 'Changed' : 'Usual pay'),
                      style: body(13, color: AppColors.quiet, weight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              Text(formatPence(pay), style: display(22, weight: FontWeight.w600)),
              const SizedBox(width: 6),
              const Icon(Icons.edit_rounded, size: 18, color: AppColors.purple),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            low
                ? "Low week: this won't cover the ${formatPence(share)} bill share, so your bill plan keeps a bit more back beforehand."
                : 'Bills ${formatPence(share)}${savings > 0 ? ' · savings ${formatPence(savings)}' : ''} · '
                    '${spending >= 0 ? 'to spend ${formatPence(spending)}' : 'savings squeezed by ${formatPence(-spending)}'}',
            style: body(13, weight: FontWeight.w600, height: 1.35),
          ),
        ],
      ),
    );
  }
}
