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
import 'quick_add_screen.dart';

/// Type a price, get a friendly yes / tight / not now.
class AffordScreen extends StatefulWidget {
  const AffordScreen({super.key});

  @override
  State<AffordScreen> createState() => _AffordScreenState();
}

class _AffordScreenState extends State<AffordScreen> {
  final _price = TextEditingController();

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final now = DateTime.now();
    final s = state.summary(now);
    final pence = parsePence(_price.text);
    final word = state.profile.frequency.periodWord;
    final billsBefore = billsDueBefore(budgetBills(state.data), now, s.period.nextPayday)
        .fold<int>(0, (sum, d) => sum + d.bill.amountPence);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                children: [
                  Row(
                    children: [
                      RoundIconButton(icon: Icons.arrow_back_rounded, label: 'Back', onTap: () => Navigator.of(context).pop()),
                      const SizedBox(width: 12),
                      Expanded(child: Text('Can I afford it?', style: display(28))),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text("Pop in the price and we'll do the maths for you.",
                      style: body(15, color: AppColors.quiet, weight: FontWeight.w600, height: 1.45)),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _price,
                    autofocus: true,
                    onChanged: (_) => setState(() {}),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                    style: display(40, weight: FontWeight.w700),
                    decoration: InputDecoration(
                      hintText: '0.00',
                      prefixIcon: Padding(
                        padding: const EdgeInsets.only(left: 18, right: 4),
                        child: Text('£', style: display(40, color: AppColors.purple, weight: FontWeight.w600)),
                      ),
                      prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                    ),
                  ),
                  const SizedBox(height: 22),
                  if (pence != null && pence > 0)
                    _Verdict(result: checkAfford(s, pence), periodWord: word)
                  else
                    ChunkyCard(
                      color: AppColors.lilac,
                      radius: 26,
                      child: Row(
                        children: [
                          const Coin(size: 64),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text('You can spend ${formatPence(s.safeTodayPence < 0 ? 0 : s.safeTodayPence)} today.',
                                style: display(22, weight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 18),
                  if (billsBefore > 0)
                    Text(
                      "Bills before payday (${formatPence(billsBefore)}) are already tucked away, so they don't count against you.",
                      style: body(14, color: AppColors.quiet, weight: FontWeight.w600, height: 1.45),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: ChunkyButton(
                label: pence != null && pence > 0 ? 'Buy it and log ${formatPence(pence)}' : 'Buy it and log it',
                onPressed: pence != null && pence > 0
                    ? () => Navigator.of(context).pushReplacement(
                          MaterialPageRoute(builder: (_) => QuickAddScreen(initialPence: pence)),
                        )
                    : null,
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Not now', style: body(16, weight: FontWeight.w800)),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _Verdict extends StatelessWidget {
  const _Verdict({required this.result, required this.periodWord});
  final AffordResult result;
  final String periodWord;

  @override
  Widget build(BuildContext context) {
    final (colour, mood, title, reason) = switch (result.verdict) {
      AffordVerdict.yes => (AppColors.mint, CoinMood.happy, 'Yes! Go for it', "Fits in today's spending money"),
      AffordVerdict.tight => (AppColors.yellow, CoinMood.unsure, 'Yes, but tight', 'It borrows from later this $periodWord'),
      AffordVerdict.notNow => (AppColors.peach, CoinMood.thinking, 'Maybe after payday', 'Your next pay will sort this'),
    };
    return ChunkyCard(
      color: colour,
      radius: 26,
      shadow: 5,
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Row(
            children: [
              Coin(size: 64, mood: mood),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: display(28)),
                    const SizedBox(height: 4),
                    Text(reason, style: body(15)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _Stat(label: 'Left today', value: result.leftTodayPence)),
              const SizedBox(width: 10),
              Expanded(child: _Stat(label: 'Left this $periodWord', value: result.leftPeriodPence)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return ChunkyCard(
      radius: 16,
      shadow: 0,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: body(13, color: AppColors.quiet)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(formatPence(value), style: display(26, weight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
