import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../budget_engine.dart';
import '../format.dart';
import '../models.dart';
import '../pay_calculator.dart';
import '../theme.dart';
import '../widgets.dart';

/// Works out take-home pay from hours, rate and overtime, with tax, NI,
/// pension and student loan, then uses it as this week's or usual pay.
class PayCalculatorScreen extends StatefulWidget {
  const PayCalculatorScreen({super.key, this.payday});

  /// Work out pay for this particular payday. Null: the current one.
  final DateTime? payday;

  @override
  State<PayCalculatorScreen> createState() => _PayCalculatorScreenState();
}

class _PayCalculatorScreenState extends State<PayCalculatorScreen> {
  late final TextEditingController _hours;
  late final TextEditingController _rate;
  final _overtime = TextEditingController();
  final _extra = TextEditingController();
  late final TextEditingController _code;
  late final TextEditingController _pension;
  late double _multiplier;
  late bool _scotland;
  late Set<StudentLoanPlan> _loans;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>().data.payCalc;
    _hours = TextEditingController(text: s.usualHours > 0 ? _trim(s.usualHours) : '');
    _rate = TextEditingController(text: s.hourlyRatePence > 0 ? penceToInput(s.hourlyRatePence) : '');
    _code = TextEditingController(text: s.taxCode);
    _pension = TextEditingController(text: _trim(s.pensionPercent));
    _multiplier = s.overtimeMultiplier;
    _scotland = s.scotland;
    _loans = s.studentLoans.toSet();
  }

  @override
  void dispose() {
    for (final c in [_hours, _rate, _overtime, _extra, _code, _pension]) {
      c.dispose();
    }
    super.dispose();
  }

  static String _trim(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();
  double _num(TextEditingController c) => double.tryParse(c.text.replaceAll(',', '')) ?? 0;

  TaxCode? get _taxCode => parseTaxCode(_code.text, scotland: _scotland);

  PayResult? _result(int weeks) {
    final rate = parsePence(_rate.text) ?? 0;
    final code = _taxCode;
    final extra = parsePence(_extra.text) ?? 0;
    final hasHours = rate > 0 && (_num(_hours) > 0 || _num(_overtime) > 0);
    if (code == null || (!hasHours && extra <= 0)) return null;
    return calculatePay(PayInput(
      hours: _num(_hours),
      hourlyRatePence: rate,
      overtimeHours: _num(_overtime),
      overtimeMultiplier: _multiplier,
      extraPence: parsePence(_extra.text) ?? 0,
      taxCode: code,
      pensionPercent: _num(_pension),
      studentLoans: _loans.toList(),
      weeksInPeriod: weeks,
    ));
  }

  void _remember(AppState state) {
    state.savePayCalc(PayCalcSettings(
      hourlyRatePence: parsePence(_rate.text) ?? 0,
      usualHours: _num(_hours),
      overtimeMultiplier: _multiplier,
      taxCode: _code.text.trim().isEmpty ? '1257L' : _code.text.trim().toUpperCase(),
      scotland: _scotland,
      pensionPercent: _num(_pension),
      studentLoans: _loans.toList(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final freq = state.profile.frequency;
    final weeks = freq.days ~/ 7;
    final word = freq.periodWord;
    final r = _result(weeks);
    final codeOk = _taxCode != null;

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
                      Expanded(child: Text('Pay calculator', style: display(28))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('Pop in your hours and we\'ll work out roughly what lands in your account this $word.',
                      style: body(15, color: AppColors.quiet, weight: FontWeight.w600, height: 1.45)),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(child: _field('Hours this $word', _hours, hint: 'e.g. 40')),
                      const SizedBox(width: 10),
                      Expanded(child: _field('Hourly rate', _rate, hint: 'e.g. 12.71', prefix: '£ ')),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(child: _field('Overtime hours', _overtime, hint: 'None')),
                      const SizedBox(width: 10),
                      Expanded(child: _field('Extra pay', _extra, hint: 'None', prefix: '£ ')),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text('Overtime pays', style: body(14, weight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (final m in const [1.0, 1.25, 1.5, 2.0]) ...[
                        Expanded(
                          child: PillChoice(
                            label: '${_trim(m)}×',
                            selected: _multiplier == m,
                            height: 42,
                            onTap: () => setState(() => _multiplier = m),
                          ),
                        ),
                        if (m != 2.0) const SizedBox(width: 6),
                      ],
                    ],
                  ),
                  const SizedBox(height: 18),
                  ChunkyCard(
                    color: AppColors.lilac,
                    radius: 20,
                    shadow: 0,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('From your payslip', style: display(18, weight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text('Set these once and they\'re remembered.',
                            style: body(13, color: AppColors.quiet, weight: FontWeight.w600)),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _field('Tax code', _code,
                                  hint: '1257L',
                                  numeric: false,
                                  error: codeOk ? null : 'Check the code'),
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: _field('Pension %', _pension, hint: '5')),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(child: Text('I live in Scotland', style: body(15, weight: FontWeight.w800))),
                            Switch(
                              value: _scotland,
                              activeTrackColor: AppColors.purple,
                              onChanged: (v) => setState(() => _scotland = v),
                            ),
                          ],
                        ),
                        Text('Student loan', style: body(14, weight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final p in StudentLoanPlan.values.where((p) => p != StudentLoanPlan.none))
                              SizedBox(
                                width: 96,
                                child: PillChoice(
                                  label: p.label,
                                  selected: _loans.contains(p),
                                  height: 40,
                                  fontSize: 14,
                                  onTap: () => setState(() => _loans.contains(p) ? _loans.remove(p) : _loans.add(p)),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (r == null)
                    Text(_prompt(), style: body(15, color: AppColors.quiet))
                  else
                    ChunkyCard(
                      color: AppColors.mint,
                      radius: 24,
                      shadow: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('You should take home', style: body(15, weight: FontWeight.w800)),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(formatPence(r.takeHomePence), style: display(52)),
                          ),
                          const SizedBox(height: 8),
                          _line('Before deductions', formatPence(r.grossPence)),
                          _line('Income tax', '− ${formatPence(r.taxPence)}'),
                          _line('National Insurance', '− ${formatPence(r.niPence)}'),
                          if (r.pensionPence > 0) _line('Pension', '− ${formatPence(r.pensionPence)}'),
                          if (r.studentLoanPence > 0) _line('Student loan', '− ${formatPence(r.studentLoanPence)}'),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  Text(
                    'An estimate using 2026/27 rates, worked out week by week. Your payslip can differ a little, '
                    'as payroll looks at the whole tax year. Pension is taken before tax.',
                    style: body(12, color: AppColors.quiet, weight: FontWeight.w600, height: 1.4),
                  ),
                ],
              ),
            ),
            // Always-visible live total, so it's clear the sum updates as you type.
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: r == null ? AppColors.white : AppColors.mint,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.ink, width: borderWidth),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(r == null ? _prompt() : 'Take home this $word',
                        style: body(15, weight: FontWeight.w800)),
                  ),
                  if (r != null) Text(formatPence(r.takeHomePence), style: display(24)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: ChunkyButton(
                label: widget.payday == null ? "Use as this $word's pay" : 'Use for ${formatDay(widget.payday!)}',
                onPressed: r == null
                    ? null
                    : () {
                        final messenger = ScaffoldMessenger.of(context);
                        _remember(state);
                        final payday = widget.payday ?? state.summary().period.start;
                        state.setPayForPayday(payday, r.takeHomePence);
                        Navigator.of(context).pop();
                        messenger.showSnackBar(
                            SnackBar(content: Text('Pay on ${formatDay(payday)} set to ${formatPence(r.takeHomePence)}')));
                      },
              ),
            ),
            TextButton(
              onPressed: r == null
                  ? null
                  : () {
                      final messenger = ScaffoldMessenger.of(context);
                      _remember(state);
                      state.setUsualPay(r.takeHomePence);
                      Navigator.of(context).pop();
                      messenger.showSnackBar(SnackBar(content: Text('Usual pay set to ${formatPence(r.takeHomePence)}')));
                    },
              child: Text('Make this my usual pay', style: body(15, color: AppColors.purple, weight: FontWeight.w800)),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  Widget _field(String label, TextEditingController c,
      {String? hint, String? prefix, bool numeric = true, String? error}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: body(14, weight: FontWeight.w800)),
        const SizedBox(height: 6),
        TextField(
          controller: c,
          onChanged: (_) => setState(() {}),
          keyboardType: numeric ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
          textCapitalization: numeric ? TextCapitalization.none : TextCapitalization.characters,
          inputFormatters: numeric ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))] : null,
          style: body(18, weight: FontWeight.w800),
          decoration: InputDecoration(hintText: hint, prefixText: prefix, errorText: error),
        ),
      ],
    );
  }

  String _prompt() {
    if (_taxCode == null) return 'Check your tax code';
    if ((parsePence(_rate.text) ?? 0) <= 0) return 'Add your hourly rate';
    return 'Add your hours';
  }

  Widget _line(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Expanded(child: Text(label, style: body(15))),
            Text(value, style: body(15, weight: FontWeight.w800)),
          ],
        ),
      );
}
