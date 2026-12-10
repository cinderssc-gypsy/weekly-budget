import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../budget_engine.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class BillSheetResult {
  const BillSheetResult.saved(Bill this.bill) : deleted = false;
  const BillSheetResult.deleted()
      : bill = null,
        deleted = true;
  final Bill? bill;
  final bool deleted;
}

const _billIcons = [
  Icons.home_rounded,
  Icons.bolt_rounded,
  Icons.phone_iphone_rounded,
  Icons.wifi_rounded,
  Icons.tv_rounded,
  Icons.account_balance_rounded,
];

IconData billIcon(Bill b) => _billIcons[b.colorIndex % _billIcons.length];
Color billColour(Bill b) => AppColors.swatches[b.colorIndex % AppColors.swatches.length];

String dueText(Bill b) => switch (b.frequency) {
      BillFrequency.weekly => 'every ${weekdayShort(b.dueDay)}',
      BillFrequency.monthly => ordinal(b.dueDay),
      BillFrequency.yearly => '${b.dueDay} ${monthShort(b.dueMonth)}',
    };

/// One bill in a list: icon, name, how much and when, weekly amount.
class BillRow extends StatelessWidget {
  const BillRow({super.key, required this.bill, this.onTap});
  final Bill bill;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ChunkyCard(
      radius: 16,
      shadow: 0,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      onTap: onTap,
      child: Row(
        children: [
          IconBadge(icon: billIcon(bill), color: billColour(bill)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(bill.name, style: body(15, weight: FontWeight.w800), overflow: TextOverflow.ellipsis),
                Text('${formatPence(bill.amountPence)} ${bill.frequency.per} · ${dueText(bill)}',
                    style: body(13, color: AppColors.quiet, weight: FontWeight.w600)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text.rich(TextSpan(children: [
            TextSpan(text: formatPence(weeklyAmountPence(bill)), style: display(18, weight: FontWeight.w600)),
            TextSpan(text: '/wk', style: body(12, color: AppColors.quiet)),
          ])),
        ],
      ),
    );
  }
}

Future<BillSheetResult?> showBillSheet(BuildContext context,
    {Bill? existing, required String Function() newId}) {
  return showModalBottomSheet<BillSheetResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cream,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      side: BorderSide(color: AppColors.ink, width: borderWidth),
    ),
    builder: (_) => _BillSheet(existing: existing, newId: newId),
  );
}

class _BillSheet extends StatefulWidget {
  const _BillSheet({this.existing, required this.newId});
  final Bill? existing;
  final String Function() newId;

  @override
  State<_BillSheet> createState() => _BillSheetState();
}

class _BillSheetState extends State<_BillSheet> {
  late final TextEditingController _name;
  late final TextEditingController _amount;
  late final TextEditingController _day;
  late BillFrequency _frequency;
  late int _weekday;
  late int _month;
  late int _colorIndex;

  @override
  void initState() {
    super.initState();
    final b = widget.existing;
    _name = TextEditingController(text: b?.name ?? '');
    _amount = TextEditingController(text: b == null ? '' : penceToInput(b.amountPence));
    _frequency = b?.frequency ?? BillFrequency.monthly;
    _weekday = b?.frequency == BillFrequency.weekly ? b!.dueDay : DateTime.monday;
    _day = TextEditingController(text: b != null && b.frequency != BillFrequency.weekly ? '${b.dueDay}' : '1');
    _month = b?.dueMonth ?? 1;
    _colorIndex = b?.colorIndex ?? DateTime.now().millisecond % AppColors.swatches.length;
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _day.dispose();
    super.dispose();
  }

  int? get _dayOfMonth {
    final d = int.tryParse(_day.text);
    return d != null && d >= 1 && d <= 31 ? d : null;
  }

  Bill? get _draft {
    final amount = parsePence(_amount.text);
    final name = _name.text.trim();
    if (name.isEmpty || amount == null || amount <= 0) return null;
    final dueDay = _frequency == BillFrequency.weekly ? _weekday : _dayOfMonth;
    if (dueDay == null) return null;
    return Bill(
      id: widget.existing?.id ?? widget.newId(),
      name: name,
      amountPence: amount,
      frequency: _frequency,
      dueDay: dueDay,
      dueMonth: _month,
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
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: Text(widget.existing == null ? 'Add a bill' : 'Edit bill', style: display(26))),
                  RoundIconButton(icon: Icons.close_rounded, label: 'Close', onTap: () => Navigator.of(context).pop()),
                ],
              ),
              const SizedBox(height: 16),
              _label('Name'),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                style: body(17, weight: FontWeight.w700),
                decoration: const InputDecoration(hintText: 'e.g. Rent'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 14),
              _label('How much?'),
              TextField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                style: display(22, weight: FontWeight.w600),
                decoration: const InputDecoration(hintText: '0.00', prefixText: '£ '),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 14),
              _label('How often?'),
              Row(
                children: [
                  for (final f in BillFrequency.values) ...[
                    Expanded(
                      child: PillChoice(
                        label: f.label,
                        selected: _frequency == f,
                        onTap: () => setState(() => _frequency = f),
                      ),
                    ),
                    if (f != BillFrequency.values.last) const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              _label(_frequency == BillFrequency.weekly ? 'Which day?' : 'Due on which day?'),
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
                Row(
                  children: [
                    SizedBox(
                      width: 110,
                      child: TextField(
                        controller: _day,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                        style: body(17, weight: FontWeight.w800),
                        decoration: const InputDecoration(hintText: '1–31'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    if (_frequency == BillFrequency.yearly) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _month,
                          style: body(16, weight: FontWeight.w800),
                          items: [
                            for (var m = 1; m <= 12; m++)
                              DropdownMenuItem(value: m, child: Text(monthLong(m))),
                          ],
                          onChanged: (m) => setState(() => _month = m ?? 1),
                        ),
                      ),
                    ] else ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text('of each month',
                            style: body(15, color: AppColors.quiet, weight: FontWeight.w700)),
                      ),
                    ],
                  ],
                ),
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
                          child: Icon(_billIcons[i], size: 20, color: AppColors.ink),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 18),
              if (draft != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    '= ${formatPence(weeklyAmountPence(draft))} tucked away each week',
                    textAlign: TextAlign.center,
                    style: body(15, color: AppColors.purple, weight: FontWeight.w800),
                  ),
                ),
              ChunkyButton(
                label: 'Save bill',
                onPressed: draft == null ? null : () => Navigator.of(context).pop(BillSheetResult.saved(draft)),
              ),
              if (widget.existing != null)
                TextButton(
                  onPressed: () => Navigator.of(context).pop(const BillSheetResult.deleted()),
                  child: Text('Delete this bill', style: body(15, color: AppColors.quiet, weight: FontWeight.w800)),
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
}
