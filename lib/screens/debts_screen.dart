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

const _debtIcons = [
  Icons.credit_card_rounded,
  Icons.account_balance_rounded,
  Icons.shopping_bag_rounded,
  Icons.directions_car_rounded,
  Icons.people_alt_rounded,
  Icons.receipt_long_rounded,
];

IconData debtIcon(Debt d) => _debtIcons[d.colorIndex % _debtIcons.length];
Color debtColour(Debt d) => AppColors.swatches[d.colorIndex % AppColors.swatches.length];

String milestoneMessage(Debt d) => switch (milestone(d)) {
      100 => 'Paid off! You did it!',
      75 => 'Three quarters gone. The finish line is in sight!',
      50 => 'Halfway there. Look at that!',
      25 => 'A quarter paid off already. Keep going!',
      _ => 'Every payment counts. You\'ve got this.',
    };

String _monthYear(DateTime d) => '${monthShort(d.month)} ${d.year}';

/// The Debts tab: everything owed, total progress, and each debt shrinking.
class DebtsScreen extends StatelessWidget {
  const DebtsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final debts = state.data.debts;
    final owed = debts.fold<int>(0, (s, d) => s + debtRemaining(d));
    final start = debts.fold<int>(0, (s, d) => s + d.startPence);
    final cleared = start - owed;
    final progress = start <= 0 ? 0.0 : cleared / start;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Row(
          children: [
            Expanded(child: Text('Debts', style: display(28))),
            ChunkyCard(
              color: AppColors.yellow,
              radius: 999,
              shadow: 3,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              onTap: () => showDebtSheet(context),
              semanticLabel: 'Add a debt',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.add_rounded, color: AppColors.ink, size: 20),
                  const SizedBox(width: 4),
                  Text('Add debt', style: body(15, weight: FontWeight.w800)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (debts.isEmpty)
          ChunkyCard(
            color: AppColors.lilac,
            radius: 24,
            child: Column(
              children: [
                const Coin(size: 90),
                const SizedBox(height: 12),
                Text('Watch your debts shrink', style: display(22, weight: FontWeight.w600), textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Text(
                  'Add a card, loan, catalogue or money you owe someone. Log each payment and see the balance go down and the finish date get closer.',
                  textAlign: TextAlign.center,
                  style: body(15, color: AppColors.quiet, weight: FontWeight.w600, height: 1.45),
                ),
              ],
            ),
          )
        else ...[
          ChunkyCard(
            color: AppColors.purple,
            radius: 24,
            shadow: 5,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Still to pay', style: body(15, color: AppColors.white, weight: FontWeight.w800)),
                Text(formatPence(owed), style: display(44, color: AppColors.white)),
                const SizedBox(height: 12),
                ChunkyProgress(value: progress),
                const SizedBox(height: 8),
                Text(
                  cleared > 0
                      ? "You've cleared ${formatPence(cleared)} of ${formatPence(start)}. Amazing!"
                      : 'Your journey starts with the first payment.',
                  style: body(14, color: AppColors.white),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final d in [...debts]..sort((a, b) => isPaidOff(a) == isPaidOff(b) ? 0 : (isPaidOff(a) ? 1 : -1))) ...[
            _DebtCard(debt: d),
            const SizedBox(height: 10),
          ],
          Text('Regular payments are set aside like bills, and show on the calendar.',
              style: body(13, color: AppColors.quiet, weight: FontWeight.w600)),
        ],
      ],
    );
  }
}

class _DebtCard extends StatelessWidget {
  const _DebtCard({required this.debt});
  final Debt debt;

  @override
  Widget build(BuildContext context) {
    final left = debtRemaining(debt);
    final done = left == 0;
    final plan = payoffPlan(debt, DateTime.now());
    return ChunkyCard(
      color: done ? AppColors.mint : AppColors.white,
      radius: 20,
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DebtDetailScreen(debtId: debt.id))),
      semanticLabel: '${debt.name}, ${formatPence(left)} left',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(icon: debtIcon(debt), color: debtColour(debt), size: 38),
              const SizedBox(width: 12),
              Expanded(child: Text(debt.name, style: body(16, weight: FontWeight.w800))),
              Text(done ? 'Paid off!' : formatPence(left), style: display(20, weight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 12),
          _ProgressBar(value: debtProgress(debt), colour: debtColour(debt)),
          const SizedBox(height: 8),
          Text(
            done
                ? milestoneMessage(debt)
                : plan.clears
                    ? '${formatPence(debt.paymentPence)} ${debt.frequency.per} · clear by ${_monthYear(plan.payoffDate!)}'
                    : '${formatPence(debt.paymentPence)} ${debt.frequency.per} · payment doesn\'t cover the interest',
            style: body(13, color: AppColors.quiet, weight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/// A chunky progress bar on a light background.
class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value, required this.colour});
  final double value;
  final Color colour;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 16,
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.ink, width: 2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: value < 0 ? 0.0 : (value > 1 ? 1.0 : value),
            heightFactor: 1,
            child: Container(color: colour),
          ),
        ),
      ),
    );
  }
}

class DebtDetailScreen extends StatelessWidget {
  const DebtDetailScreen({super.key, required this.debtId});
  final String debtId;

  Future<void> _logPayment(BuildContext context, Debt d) async {
    final state = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    final before = milestone(d);
    final pence = await _askAmount(
      context,
      title: 'Log a payment',
      message: 'How much did you pay towards ${d.name}?',
      initial: d.paymentPence < debtRemaining(d) ? d.paymentPence : debtRemaining(d),
      action: 'Log payment',
    );
    if (pence == null || pence <= 0) return;
    state.addDebtPayment(d.id, pence);
    final updated = state.data.debts.firstWhere((x) => x.id == d.id);
    final after = milestone(updated);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(after > before
            ? milestoneMessage(updated)
            : '${formatPence(pence)} paid. ${formatPence(debtRemaining(updated))} to go!'),
      ));
  }

  Future<void> _updateBalance(BuildContext context, Debt d) async {
    final state = context.read<AppState>();
    final pence = await _askAmount(
      context,
      title: 'Update the balance',
      message: 'Check your statement or app and pop in what you owe right now. Payments from now on come off this.',
      initial: debtRemaining(d),
      action: 'Update',
    );
    if (pence == null || pence < 0) return;
    state.saveDebt(d.copyWith(balancePence: pence, balanceAt: DateTime.now()));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final i = state.data.debts.indexWhere((d) => d.id == debtId);
    if (i < 0) return const Scaffold();
    final d = state.data.debts[i];
    final left = debtRemaining(d);
    final done = left == 0;
    final plan = payoffPlan(d, DateTime.now());
    final history = [...d.payments]..sort((a, b) => b.date.compareTo(a.date));

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Row(
              children: [
                RoundIconButton(icon: Icons.arrow_back_rounded, label: 'Back', onTap: () => Navigator.of(context).pop()),
                const SizedBox(width: 12),
                Expanded(child: Text(d.name, style: display(26), overflow: TextOverflow.ellipsis)),
                RoundIconButton(icon: Icons.edit_rounded, label: 'Edit', onTap: () => showDebtSheet(context, existing: d)),
              ],
            ),
            const SizedBox(height: 16),
            ChunkyCard(
              color: done ? AppColors.mint : debtColour(d),
              radius: 26,
              shadow: 5,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(done ? 'All paid off' : 'Left to pay', style: body(15, weight: FontWeight.w800)),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(formatPence(left), style: display(48)),
                            ),
                          ],
                        ),
                      ),
                      Coin(size: 70, mood: done || milestone(d) >= 50 ? CoinMood.happy : CoinMood.thinking),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _ProgressBar(value: debtProgress(d), colour: AppColors.white),
                  const SizedBox(height: 8),
                  Text('${(debtProgress(d) * 100).floor()}% of ${formatPence(d.startPence)} paid off',
                      style: body(14, weight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(milestoneMessage(d), style: body(14, weight: FontWeight.w600)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (!done) ...[
              ChunkyButton(label: "I've made a payment", icon: Icons.check_rounded, onPressed: () => _logPayment(context, d)),
              const SizedBox(height: 10),
              ChunkyButton(
                label: 'Update the balance',
                color: AppColors.white,
                textColor: AppColors.ink,
                onPressed: () => _updateBalance(context, d),
              ),
              const SizedBox(height: 18),
              ChunkyCard(
                color: AppColors.lilac,
                radius: 20,
                shadow: 0,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('The plan', style: display(19, weight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    if (plan.clears) ...[
                      Text(
                        '${formatPence(d.paymentPence)} ${d.frequency.per}, due ${_dueText(d)}. '
                        '${plan.payments.length} ${plan.payments.length == 1 ? 'payment' : 'payments'} to go, '
                        'clear by ${formatDay(plan.payoffDate!)} ${plan.payoffDate!.year}.',
                        style: body(15, height: 1.4),
                      ),
                      if (plan.interestPence > 0) ...[
                        const SizedBox(height: 4),
                        Text('About ${formatPence(plan.interestPence)} of that is interest at ${d.aprPercent}% APR.',
                            style: body(14, color: AppColors.quiet, weight: FontWeight.w600)),
                      ],
                    ] else
                      Text(
                        d.paymentPence <= 0
                            ? 'Add a regular payment to see when it will be cleared.'
                            : "At this rate the payment doesn't cover the interest, so the balance won't go down. "
                                'A bigger payment, or asking the lender about a lower rate, would help.',
                        style: body(15, height: 1.4),
                      ),
                  ],
                ),
              ),
              if (plan.clears) ...[
                const SizedBox(height: 18),
                SectionHeader('Coming up'),
                for (final p in plan.payments.take(6))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(child: Text(formatDay(p.date), style: body(15))),
                        Text(formatPence(p.pence), style: body(15, weight: FontWeight.w800)),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 110,
                          child: Text('${formatPence(p.balanceAfterPence)} left',
                              textAlign: TextAlign.right, style: body(14, color: AppColors.quiet, weight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
            const SizedBox(height: 18),
            SectionHeader('Payments made', action: history.isEmpty ? null : formatPence(debtPaidTotal(d))),
            if (history.isEmpty)
              Text('None yet. Tap "I\'ve made a payment" after each one.', style: body(15, color: AppColors.quiet))
            else
              for (final p in history)
                Dismissible(
                  key: ValueKey(p.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 16),
                    color: AppColors.peach,
                    child: const Icon(Icons.delete_rounded, color: AppColors.ink),
                  ),
                  onDismissed: (_) => state.removeDebtPayment(d.id, p.id),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle_rounded, color: AppColors.purple, size: 20),
                        const SizedBox(width: 8),
                        Expanded(child: Text(formatDay(p.date), style: body(15))),
                        Text(formatPence(p.pence), style: body(15, weight: FontWeight.w800)),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

String _dueText(Debt d) => d.frequency == BillFrequency.weekly ? 'every ${weekdayLong(d.dueDay)}' : 'on the ${ordinal(d.dueDay)}';

Future<int?> _askAmount(BuildContext context,
    {required String title, required String message, required int initial, required String action}) {
  final ctrl = TextEditingController(text: penceToInput(initial));
  return showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: display(24)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: body(15, color: AppColors.quiet, weight: FontWeight.w600, height: 1.4)),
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
          child: Text(action, style: body(16, color: AppColors.purple, weight: FontWeight.w800)),
        ),
      ],
    ),
  );
}

/// Add or edit a debt.
Future<void> showDebtSheet(BuildContext context, {Debt? existing}) async {
  final state = context.read<AppState>();
  final navigator = Navigator.of(context);
  final result = await showModalBottomSheet<_DebtSheetResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cream,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      side: BorderSide(color: AppColors.ink, width: borderWidth),
    ),
    builder: (_) => _DebtSheet(existing: existing, newId: state.newId),
  );
  if (result == null) return;
  if (result.deleted) {
    state.deleteDebt(existing!.id);
    navigator.popUntil((r) => r.isFirst);
  } else {
    state.saveDebt(result.debt!);
  }
}

class _DebtSheetResult {
  const _DebtSheetResult(this.debt, this.deleted);
  final Debt? debt;
  final bool deleted;
}

class _DebtSheet extends StatefulWidget {
  const _DebtSheet({this.existing, required this.newId});
  final Debt? existing;
  final String Function() newId;

  @override
  State<_DebtSheet> createState() => _DebtSheetState();
}

class _DebtSheetState extends State<_DebtSheet> {
  late final TextEditingController _name;
  late final TextEditingController _balance;
  late final TextEditingController _payment;
  late final TextEditingController _day;
  late final TextEditingController _apr;
  late BillFrequency _frequency;
  late int _weekday;
  late int _colorIndex;

  @override
  void initState() {
    super.initState();
    final d = widget.existing;
    _name = TextEditingController(text: d?.name ?? '');
    _balance = TextEditingController(text: d == null ? '' : penceToInput(debtRemaining(d)));
    _payment = TextEditingController(text: d == null ? '' : penceToInput(d.paymentPence));
    _frequency = d?.frequency ?? BillFrequency.monthly;
    _weekday = d != null && d.frequency == BillFrequency.weekly ? d.dueDay : DateTime.friday;
    _day = TextEditingController(text: d != null && d.frequency != BillFrequency.weekly ? '${d.dueDay}' : '1');
    _apr = TextEditingController(text: d == null || d.aprPercent == 0 ? '' : '${d.aprPercent}');
    _colorIndex = d?.colorIndex ?? DateTime.now().millisecond % AppColors.swatches.length;
  }

  @override
  void dispose() {
    for (final c in [_name, _balance, _payment, _day, _apr]) {
      c.dispose();
    }
    super.dispose();
  }

  Debt? get _draft {
    final name = _name.text.trim();
    final balance = parsePence(_balance.text);
    final payment = parsePence(_payment.text) ?? 0;
    if (name.isEmpty || balance == null || balance <= 0 || payment < 0) return null;
    final dueDay = _frequency == BillFrequency.weekly ? _weekday : int.tryParse(_day.text);
    if (dueDay == null || dueDay < 1 || dueDay > 31) return null;
    final apr = double.tryParse(_apr.text.replaceAll('%', '').trim()) ?? 0;
    final e = widget.existing;
    if (e == null) {
      return Debt(
        id: widget.newId(),
        name: name,
        startPence: balance,
        balancePence: balance,
        balanceAt: DateTime.now(),
        paymentPence: payment,
        frequency: _frequency,
        dueDay: dueDay,
        aprPercent: apr,
        colorIndex: _colorIndex,
      );
    }
    final balanceChanged = balance != debtRemaining(e);
    return e.copyWith(
      name: name,
      balancePence: balanceChanged ? balance : null,
      balanceAt: balanceChanged ? DateTime.now() : null,
      startPence: balance > e.startPence ? balance : null,
      paymentPence: payment,
      frequency: _frequency,
      dueDay: dueDay,
      aprPercent: apr,
      colorIndex: _colorIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: Text(widget.existing == null ? 'Add a debt' : 'Edit debt', style: display(26))),
                  RoundIconButton(icon: Icons.close_rounded, label: 'Close', onTap: () => Navigator.of(context).pop()),
                ],
              ),
              const SizedBox(height: 16),
              _label('What is it?'),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                style: body(17),
                decoration: const InputDecoration(hintText: 'e.g. Credit card, Klarna, loan'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 14),
              _label('How much do you owe right now?'),
              _money(_balance),
              const SizedBox(height: 14),
              _label('Regular payment'),
              _money(_payment),
              const SizedBox(height: 14),
              _label('How often?'),
              Row(
                children: [
                  for (final f in const [BillFrequency.weekly, BillFrequency.monthly]) ...[
                    Expanded(
                      child: PillChoice(label: f.label, selected: _frequency == f, onTap: () => setState(() => _frequency = f)),
                    ),
                    if (f == BillFrequency.weekly) const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              _label(_frequency == BillFrequency.weekly ? 'Which day?' : 'Day of the month'),
              if (_frequency == BillFrequency.weekly)
                Row(
                  children: [
                    for (var d = 1; d <= 7; d++) ...[
                      Expanded(
                        child: PillChoice(
                          label: weekdayShort(d),
                          selected: _weekday == d,
                          selectedColor: AppColors.mint,
                          radius: 999,
                          height: 44,
                          fontSize: 13,
                          onTap: () => setState(() => _weekday = d),
                        ),
                      ),
                      if (d < 7) const SizedBox(width: 4),
                    ],
                  ],
                )
              else
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: _day,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                    style: body(17, weight: FontWeight.w800),
                    decoration: const InputDecoration(hintText: '1–31'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              const SizedBox(height: 14),
              _label('Interest rate (APR %), if any'),
              SizedBox(
                width: 140,
                child: TextField(
                  controller: _apr,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                  style: body(17, weight: FontWeight.w800),
                  decoration: const InputDecoration(hintText: '0', suffixText: '%'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(height: 4),
              Text('Only used to estimate when it\'s cleared. Leave blank for 0% or money owed to people.',
                  style: body(13, color: AppColors.quiet, weight: FontWeight.w600)),
              const SizedBox(height: 14),
              _label('Colour'),
              Row(
                children: [
                  for (var i = 0; i < AppColors.swatches.length; i++) ...[
                    Semantics(
                      button: true,
                      selected: _colorIndex == i,
                      label: 'Colour ${i + 1}',
                      child: GestureDetector(
                        onTap: () => setState(() => _colorIndex = i),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.swatches[i],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.ink, width: _colorIndex == i ? 3.5 : 2),
                          ),
                          child: Icon(_debtIcons[i], size: 20, color: AppColors.ink),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 20),
              ChunkyButton(
                label: 'Save debt',
                onPressed: draft == null ? null : () => Navigator.of(context).pop(_DebtSheetResult(draft, false)),
              ),
              if (widget.existing != null)
                TextButton(
                  onPressed: () => Navigator.of(context).pop(const _DebtSheetResult(null, true)),
                  child: Text('Delete this debt', style: body(15, color: AppColors.quiet, weight: FontWeight.w800)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: body(15, weight: FontWeight.w800)),
      );

  Widget _money(TextEditingController c) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        style: display(22, weight: FontWeight.w600),
        decoration: const InputDecoration(hintText: '0.00', prefixText: '£ '),
        onChanged: (_) => setState(() {}),
      );
}
