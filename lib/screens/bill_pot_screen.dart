import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../bill_pot.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets.dart';

/// Shows every payday, bill and debt payment for the next year with the bill
/// pot after each, so it's clear every bill is paid on time.
class BillPotScreen extends StatefulWidget {
  const BillPotScreen({super.key, this.startPence});

  /// Money available for bills right now (bank balance minus savings), if known.
  final int? startPence;

  @override
  State<BillPotScreen> createState() => _BillPotScreenState();
}

class _BillPotScreenState extends State<BillPotScreen> {
  int _months = 3;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final now = DateTime.now();
    final summary = state.summary(now);
    final required = requiredBillPot(state.data, now);

    // How much is in the pot today.
    final int? available = widget.startPence ??
        (summary.fromBalance ? summary.balance!.pence - summary.savingsPence : null);
    final assumed = available == null;
    final int start = available == null ? required : (available >= required ? required : available);
    final plan = potPlan(state.data, now, start);
    final short = plan.firstShort;
    final catchUp = short == null ? 0 : catchUpPerPayday(state.data, now, start);
    final low = plan.lowest;

    final cutoff = DateTime(now.year, now.month + _months, now.day);
    final shown = plan.steps.where((s) => s.event.date.isBefore(cutoff)).toList();

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Row(
              children: [
                RoundIconButton(icon: Icons.arrow_back_rounded, label: 'Back', onTap: () => Navigator.of(context).pop()),
                const SizedBox(width: 12),
                Expanded(child: Text('Bill plan', style: display(28))),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'All bills and debt payments share one pot. Each payday puts in ${formatPence(plan.sharePerPaydayPence)}, '
              'and each bill comes out on its date. Here\'s the next year, day by day.',
              style: body(15, color: AppColors.quiet, weight: FontWeight.w600, height: 1.45),
            ),
            const SizedBox(height: 16),
            if (short == null)
              ChunkyCard(
                color: AppColors.mint,
                radius: 24,
                shadow: 5,
                child: Row(
                  children: [
                    const Coin(size: 64),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Every bill gets paid on time', style: display(21, weight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          Text(
                            assumed
                                ? 'As long as ${formatPence(required)} is in your bill money today. Check in with your bank balance to use your real figure.'
                                : 'For the whole of the next year, with your paydays as normal.',
                            style: body(14, height: 1.35),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else
              ChunkyCard(
                color: AppColors.peach,
                radius: 24,
                shadow: 5,
                child: Row(
                  children: [
                    const Coin(size: 64, mood: CoinMood.thinking),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${short.event.label} on ${formatDay(short.event.date)} would be short',
                              style: display(20, weight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          Text(
                            catchUp == null
                                ? "It's due before your next payday and there isn't quite enough yet. "
                                    'It may be worth contacting them early to ask about moving the date.'
                                : 'Put an extra ${formatPence(catchUp)} aside from each payday and every bill is covered. '
                                    'Or keep back ${formatPence(required - start)} more from what\'s in the bank.',
                            style: body(14, height: 1.35),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            if (low != null && short == null) ...[
              const SizedBox(height: 12),
              Text(
                'Tightest day: ${formatDay(low.event.date)} ${low.event.date.year}, when the pot gets down to ${formatPence(low.potAfterPence)}.',
                style: body(14, color: AppColors.quiet, weight: FontWeight.w700),
              ),
            ],
            const SizedBox(height: 18),
            ChunkyCard(
              color: AppColors.lilac,
              radius: 16,
              shadow: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(child: Text('In the pot today', style: body(15, weight: FontWeight.w800))),
                  Text(formatPence(start), style: display(20, weight: FontWeight.w600)),
                ],
              ),
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < shown.length; i++) ...[
              if (i == 0 || shown[i].event.date.month != shown[i - 1].event.date.month)
                Padding(
                  padding: const EdgeInsets.only(top: 14, bottom: 6),
                  child: Text('${monthLong(shown[i].event.date.month)} ${shown[i].event.date.year}',
                      style: display(18, weight: FontWeight.w600)),
                ),
              _StepRow(step: shown[i]),
            ],
            const SizedBox(height: 14),
            if (_months < 12)
              Center(
                child: TextButton(
                  onPressed: () => setState(() => _months = _months < 6 ? 6 : 12),
                  child: Text('Show more months', style: body(15, color: AppColors.purple, weight: FontWeight.w800)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.step});
  final PotStep step;

  @override
  Widget build(BuildContext context) {
    final e = step.event;
    final (colour, icon, tag) = switch (e.kind) {
      PotEventKind.payday => (AppColors.mint, Icons.payments_rounded, 'Payday share'),
      PotEventKind.bill => (AppColors.pink, Icons.receipt_long_rounded, 'Bill'),
      PotEventKind.debt => (AppColors.sky, Icons.trending_down_rounded, 'Debt payment'),
    };
    final shortHere = step.potAfterPence < 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: shortHere ? AppColors.peach : AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.ink, width: 1.5),
      ),
      child: Row(
        children: [
          IconBadge(icon: icon, color: colour, size: 32),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.kind == PotEventKind.payday ? 'Payday' : e.label,
                    style: body(14, weight: FontWeight.w800), overflow: TextOverflow.ellipsis),
                Text('${formatDay(e.date)} · $tag', style: body(12, color: AppColors.quiet, weight: FontWeight.w600)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                e.changePence >= 0 ? '+${formatPence(e.changePence)}' : formatPence(e.changePence),
                style: body(14, color: e.changePence >= 0 ? AppColors.purple : AppColors.ink, weight: FontWeight.w800),
              ),
              Text('pot ${formatPence(step.potAfterPence)}', style: body(12, color: AppColors.quiet, weight: FontWeight.w700)),
            ],
          ),
        ],
      ),
    );
  }
}
