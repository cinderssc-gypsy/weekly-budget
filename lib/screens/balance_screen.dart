import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../bill_pot.dart';
import '../budget_engine.dart';
import '../debts.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'bill_pot_screen.dart';
import 'bill_sheet.dart';
import '../savings.dart';

/// "What's in your bank right now?" – the budget then works from the real
/// balance until payday, keeping back what belongs to bills.
class BalanceScreen extends StatefulWidget {
  const BalanceScreen({super.key});

  @override
  State<BalanceScreen> createState() => _BalanceScreenState();
}

class _BalanceScreenState extends State<BalanceScreen> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final now = DateTime.now();
    final current = state.summary(now);
    final period = current.period;
    final word = state.profile.frequency.periodWord;
    final weeks = period.lengthDays ~/ 7;
    final savings = weeklySavingsTotal(state.data) * weeks;
    final balance = parsePence(_ctrl.text);
    final dueSoon = billsDueBefore(budgetBills(state.data), now, period.nextPayday);
    final dueSoonPence = dueSoon.fold<int>(0, (s, d) => s + d.bill.amountPence);
    final kept = requiredBillPot(state.data, now);
    final buffer = kept - dueSoonPence;
    final daysLeft = daysBetween(now, period.nextPayday);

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
                      Expanded(child: Text("What's in the bank?", style: display(28))),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Check your banking app and pop in your balance. Until payday on ${formatDay(period.nextPayday)}, we\'ll work from the real number.',
                    style: body(15, color: AppColors.quiet, weight: FontWeight.w600, height: 1.45),
                  ),
                  if (current.fromBalance) ...[
                    const SizedBox(height: 12),
                    ChunkyCard(
                      color: AppColors.lilac,
                      radius: 16,
                      shadow: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Text(
                        'Last check-in: ${formatPence(current.balance!.pence)} on ${formatDay(current.balance!.at)}, ${_time(current.balance!.at)}',
                        style: body(14),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  TextField(
                    controller: _ctrl,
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
                  const SizedBox(height: 20),
                  if (balance != null)
                    _Breakdown(
                      balance: balance,
                      kept: kept,
                      savings: savings,
                      daysLeft: daysLeft,
                      periodWord: word,
                    ),
                  const SizedBox(height: 18),
                  SectionHeader('Needed for bills · ${formatPence(kept)}'),
                  const SizedBox(height: 4),
                  Text(
                    'All your bills and debt payments are treated as one pot and checked day by day for the next year. '
                    'This is the least the pot needs now so every one is paid on its date, with each payday putting in its share.',
                    style: body(13, color: AppColors.quiet, weight: FontWeight.w600, height: 1.4),
                  ),
                  const SizedBox(height: 10),
                  for (final d in dueSoon) ...[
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
                                Text('Due ${formatDay(d.date)}, before payday',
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
                  if (buffer > 0) ...[
                    ChunkyCard(
                      radius: 16,
                      shadow: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      child: Row(
                        children: [
                          const IconBadge(icon: Icons.shield_rounded, color: AppColors.lilac, size: 36),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Buffer for later bills', style: body(15, weight: FontWeight.w800)),
                                Text('Some months have fewer paydays than others. This tops up the pot for those.',
                                    style: body(13, color: AppColors.quiet, weight: FontWeight.w600)),
                              ],
                            ),
                          ),
                          Text(formatPence(buffer), style: display(17, weight: FontWeight.w600)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (kept == 0)
                    Text('Your paydays cover every bill on time. Nothing needs keeping back.',
                        style: body(15, color: AppColors.quiet)),
                  const SizedBox(height: 4),
                  Center(
                    child: TextButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => BillPotScreen(startPence: balance == null ? null : balance - savings)),
                      ),
                      icon: const Icon(Icons.event_available_rounded, color: AppColors.purple),
                      label: Text('See every bill being paid', style: body(15, color: AppColors.purple, weight: FontWeight.w800)),
                    ),
                  ),
                  if (current.fromBalance) ...[
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton(
                        onPressed: () {
                          state.clearBalance();
                          Navigator.of(context).pop();
                        },
                        child: Text('Stop using my balance', style: body(15, color: AppColors.quiet, weight: FontWeight.w800)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: ChunkyButton(
                label: 'Use this balance',
                onPressed: balance == null
                    ? null
                    : () {
                        final messenger = ScaffoldMessenger.of(context);
                        state.setBalance(balance);
                        Navigator.of(context).pop();
                        messenger
                          ..hideCurrentSnackBar()
                          ..showSnackBar(const SnackBar(content: Text('Balance saved. Your numbers are now based on it.')));
                      },
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _time(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({
    required this.balance,
    required this.kept,
    required this.savings,
    required this.daysLeft,
    required this.periodWord,
  });

  final int balance;
  final int kept;
  final int savings;
  final int daysLeft;
  final String periodWord;

  @override
  Widget build(BuildContext context) {
    final free = balance - kept - savings;
    final perDay = free <= 0 ? 0 : free ~/ daysLeft;
    return ChunkyCard(
      color: free >= 0 ? AppColors.mint : AppColors.peach,
      radius: 24,
      shadow: 5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _row('In the bank', formatPence(balance)),
          _row('Needed for bills', '− ${formatPence(kept)}'),
          if (savings > 0) _row('Savings this $periodWord', '− ${formatPence(savings)}'),
          const Divider(color: AppColors.ink, thickness: 2, height: 20),
          free >= 0
              ? _row('Yours to spend until payday', formatPence(free), big: true)
              : _row('Short by', formatPence(-free), big: true),
          const SizedBox(height: 6),
          Text(
            free >= 0
                ? "That's about ${formatPence(perDay)} a day for $daysLeft ${daysLeft == 1 ? 'day' : 'days'}."
                : "Your bills need a bit more than you've got right now. That's okay, it's good to know. Go gently until payday.",
            style: body(14, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {bool big = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(child: Text(label, style: body(big ? 16 : 15, weight: FontWeight.w800))),
            Text(value, style: display(big ? 26 : 17, weight: FontWeight.w600)),
          ],
        ),
      );
}
