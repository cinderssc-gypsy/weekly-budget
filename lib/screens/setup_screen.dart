import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../budget_engine.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'bill_sheet.dart';

/// First-run setup: welcome → pay → bills → savings.
/// With [editing] true it opens straight on the pay step and returns to
/// Settings when done.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, this.editing = false});
  final bool editing;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late int _step;
  PayFrequency _frequency = PayFrequency.weekly;
  int _weekday = DateTime.friday;
  DateTime? _nextPayday;
  final _payCtrl = TextEditingController();
  final _savingsCtrl = TextEditingController(text: '0.00');
  bool _payVaries = true;

  @override
  void initState() {
    super.initState();
    _step = widget.editing ? 1 : 0;
    final state = context.read<AppState>();
    final p = state.data.profile;
    if (p != null) {
      _frequency = p.frequency;
      _weekday = p.anchorPayday.weekday;
      _nextPayday = periodFor(p, DateTime.now()).nextPayday;
      _payCtrl.text = penceToInput(p.usualPayPence);
      _savingsCtrl.text = penceToInput(p.weeklySavingsPence);
      _payVaries = p.payVaries;
    }
  }

  @override
  void dispose() {
    _payCtrl.dispose();
    _savingsCtrl.dispose();
    super.dispose();
  }

  /// The next few dates that fall on the chosen payday weekday.
  List<DateTime> get _paydayOptions {
    final today = dateOnly(DateTime.now());
    var first = addDays(today, (_weekday - today.weekday + 7) % 7);
    if (first == today) first = addDays(first, 7);
    final count = _frequency.days ~/ 7;
    return List.generate(count, (i) => addDays(first, i * 7));
  }

  int? get _payPence => parsePence(_payCtrl.text);
  int get _savingsPence => parsePence(_savingsCtrl.text) ?? 0;

  bool get _payStepValid {
    final pay = _payPence;
    final options = _paydayOptions;
    return pay != null && pay > 0 && (options.length == 1 || (_nextPayday != null && options.contains(_nextPayday)));
  }

  DateTime get _chosenPayday {
    final options = _paydayOptions;
    if (options.length == 1) return options.first;
    return options.contains(_nextPayday) ? _nextPayday! : options.first;
  }

  void _finish() {
    final state = context.read<AppState>();
    state.saveProfile(PayProfile(
      frequency: _frequency,
      anchorPayday: _chosenPayday,
      usualPayPence: _payPence!,
      payVaries: _payVaries,
      weeklySavingsPence: _savingsPence,
    ));
    if (widget.editing) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: switch (_step) {
          0 => _welcome(),
          1 => _payStep(),
          2 => _billsStep(),
          _ => _savingsStep(),
        },
      ),
    );
  }

  Widget _progress() {
    return Row(
      children: List.generate(4, (i) {
        return Expanded(
          child: Container(
            height: 12,
            margin: EdgeInsets.only(right: i < 3 ? 8 : 0),
            decoration: BoxDecoration(
              color: i <= _step ? AppColors.purple : AppColors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppColors.ink, width: 2),
            ),
          ),
        );
      }),
    );
  }

  Widget _stepScaffold({
    required String title,
    required String subtitle,
    required List<Widget> children,
    required String buttonLabel,
    required VoidCallback? onNext,
  }) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            children: [
              Row(
                children: [
                  if (_step > (widget.editing ? 1 : 0)) ...[
                    RoundIconButton(icon: Icons.arrow_back_rounded, label: 'Back', onTap: () => setState(() => _step--)),
                    const SizedBox(width: 12),
                  ] else if (widget.editing) ...[
                    RoundIconButton(icon: Icons.close_rounded, label: 'Close', onTap: () => Navigator.of(context).pop()),
                    const SizedBox(width: 12),
                  ],
                  Expanded(child: _progress()),
                ],
              ),
              const SizedBox(height: 16),
              Text('Step ${_step + 1} of 4', style: body(14, color: AppColors.quiet, weight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(title, style: display(32)),
              const SizedBox(height: 8),
              Text(subtitle, style: body(15, color: AppColors.quiet, weight: FontWeight.w600, height: 1.45)),
              const SizedBox(height: 20),
              ...children,
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: ChunkyButton(label: buttonLabel, onPressed: onNext),
        ),
      ],
    );
  }

  Widget _welcome() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Spacer(),
          Image.asset('assets/icon/logo.png', width: 170, height: 170, semanticLabel: 'Sunny Days logo: a smiling sun'),
          const SizedBox(height: 18),
          Text('Sunny Days', textAlign: TextAlign.center, style: display(40, color: AppColors.purple)),
          Text('Budget', textAlign: TextAlign.center, style: body(16, color: AppColors.quiet, weight: FontWeight.w800)),
          const SizedBox(height: 18),
          Text('Money, but happier', textAlign: TextAlign.center, style: display(30)),
          const SizedBox(height: 12),
          Text(
            'Know exactly what you can spend today, with bills sorted into weekly bite-size bits.',
            textAlign: TextAlign.center,
            style: body(17, color: AppColors.quiet, weight: FontWeight.w600, height: 1.45),
          ),
          const SizedBox(height: 10),
          Text('Everything stays on your phone.',
              textAlign: TextAlign.center, style: body(14, color: AppColors.quiet, weight: FontWeight.w700)),
          const Spacer(),
          ChunkyButton(label: "Let's get started", onPressed: () => setState(() => _step = 1)),
        ],
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(text, style: body(15, weight: FontWeight.w800)),
      );

  Widget _payStep() {
    final options = _paydayOptions;
    return _stepScaffold(
      title: "Let's talk payday!",
      subtitle: 'Your budget runs payday to payday, just like your money does.',
      buttonLabel: widget.editing ? 'Next: savings' : 'Next: your bills',
      onNext: _payStepValid
          ? () => setState(() => _step = widget.editing ? 3 : 2)
          : null,
      children: [
        _label('How often are you paid?'),
        Row(
          children: [
            for (final f in PayFrequency.values) ...[
              Expanded(
                child: PillChoice(
                  label: f.label,
                  selected: _frequency == f,
                  onTap: () => setState(() {
                    _frequency = f;
                    _nextPayday = null;
                  }),
                ),
              ),
              if (f != PayFrequency.values.last) const SizedBox(width: 8),
            ],
          ],
        ),
        const SizedBox(height: 18),
        _label('Which day is payday?'),
        Row(
          children: [
            for (var d = 1; d <= 7; d++) ...[
              Expanded(
                child: PillChoice(
                  label: weekdayShort(d),
                  selected: _weekday == d,
                  selectedColor: AppColors.mint,
                  radius: 999,
                  height: 46,
                  fontSize: 13,
                  onTap: () => setState(() {
                    _weekday = d;
                    _nextPayday = null;
                  }),
                ),
              ),
              if (d < 7) const SizedBox(width: 4),
            ],
          ],
        ),
        if (options.length > 1) ...[
          const SizedBox(height: 18),
          _label('When is your next payday?'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final o in options)
                SizedBox(
                  width: 150,
                  child: PillChoice(
                    label: formatDay(o),
                    selected: _nextPayday == o,
                    selectedColor: AppColors.sky,
                    onTap: () => setState(() => _nextPayday = o),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 18),
        _label('Usual take-home pay'),
        _MoneyField(controller: _payCtrl, suffix: 'each ${_frequency.periodWord}', onChanged: () => setState(() {})),
        const SizedBox(height: 6),
        Text('What lands in your account after tax.', style: body(13, color: AppColors.quiet, weight: FontWeight.w600)),
        const SizedBox(height: 18),
        ChunkyCard(
          color: AppColors.lilac,
          shadow: 0,
          radius: 18,
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('My pay changes week to week', style: body(15, weight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text("Overtime or shifts? Edit each week's pay when it lands.",
                        style: body(13, color: AppColors.quiet, weight: FontWeight.w600, height: 1.35)),
                  ],
                ),
              ),
              Switch(
                value: _payVaries,
                activeTrackColor: AppColors.purple,
                onChanged: (v) => setState(() => _payVaries = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openBill([Bill? existing]) async {
    final state = context.read<AppState>();
    final result = await showBillSheet(context, existing: existing, newId: state.newId);
    if (result == null) return;
    if (result.deleted) {
      state.deleteBill(existing!.id);
    } else {
      state.saveBill(result.bill!);
    }
  }

  Widget _billsStep() {
    final bills = context.watch<AppState>().data.bills;
    return _stepScaffold(
      title: "What bills do you pay?",
      subtitle: "Add your regular bills. We'll split each one into a weekly amount so no week gets hit hard.",
      buttonLabel: bills.isEmpty ? 'Skip for now' : 'Next: savings',
      onNext: () => setState(() => _step = 3),
      children: [
        for (final b in bills) ...[
          BillRow(bill: b, onTap: () => _openBill(b)),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 4),
        ChunkyCard(
          color: AppColors.yellow,
          radius: 18,
          onTap: () => _openBill(),
          semanticLabel: 'Add a bill',
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.add_rounded, color: AppColors.ink),
              const SizedBox(width: 6),
              Text('Add a bill', style: body(16, weight: FontWeight.w800)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text('Ideas: rent, council tax, energy, water, phone, internet, TV licence, subscriptions.',
            style: body(13, color: AppColors.quiet, weight: FontWeight.w600, height: 1.4)),
      ],
    );
  }

  Widget _savingsStep() {
    final state = context.watch<AppState>();
    final weeks = _frequency.days ~/ 7;
    final pay = _payPence ?? 0;
    final billsPence = weeklyBillsPence(state.data.bills) * weeks;
    final savings = _savingsPence * weeks;
    final left = pay - billsPence - savings;
    return _stepScaffold(
      title: 'A little for future you?',
      subtitle: 'Put a bit aside each week, even £5 adds up. You can skip this and add it later.',
      buttonLabel: widget.editing ? 'Save changes' : "Let's go!",
      onNext: _finish,
      children: [
        _label('Save each week'),
        _MoneyField(controller: _savingsCtrl, suffix: 'a week', onChanged: () => setState(() {})),
        const SizedBox(height: 20),
        ChunkyCard(
          color: AppColors.mint,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Your ${_frequency.periodWord} at a glance', style: display(19, weight: FontWeight.w600)),
              const SizedBox(height: 10),
              _sumRow('Pay', formatPence(pay)),
              _sumRow('Bills tucked away', '− ${formatPence(billsPence)}'),
              _sumRow('Savings', '− ${formatPence(savings)}'),
              const Divider(color: AppColors.ink, thickness: 2, height: 20),
              _sumRow('To live on', formatPence(left), big: true),
            ],
          ),
        ),
        if (left < 0) ...[
          const SizedBox(height: 12),
          Text("Bills and savings are more than your pay. That's okay, you can tweak them any time.",
              style: body(14, color: AppColors.quiet, weight: FontWeight.w700, height: 1.4)),
        ],
      ],
    );
  }

  Widget _sumRow(String label, String value, {bool big = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(child: Text(label, style: body(big ? 17 : 15, weight: FontWeight.w800))),
            Text(value, style: display(big ? 26 : 17, weight: FontWeight.w600)),
          ],
        ),
      );
}

/// A big money input with a £ sign.
class _MoneyField extends StatelessWidget {
  const _MoneyField({required this.controller, required this.suffix, required this.onChanged});
  final TextEditingController controller;
  final String suffix;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: (_) => onChanged(),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      style: display(28, weight: FontWeight.w600),
      decoration: InputDecoration(
        hintText: '0.00',
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 16, right: 4),
          child: Text('£', style: display(28, color: AppColors.purple, weight: FontWeight.w600)),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        suffixText: suffix,
        suffixStyle: body(14, color: AppColors.quiet, weight: FontWeight.w800),
      ),
    );
  }
}
