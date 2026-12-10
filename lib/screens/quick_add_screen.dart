import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Log spending in a few taps: amount on the keypad, card or cash, category.
class QuickAddScreen extends StatefulWidget {
  const QuickAddScreen({super.key, this.initialPence = 0});
  final int initialPence;

  @override
  State<QuickAddScreen> createState() => _QuickAddScreenState();
}

class _QuickAddScreenState extends State<QuickAddScreen> {
  late String _digits;
  PayMethod _method = PayMethod.card;
  String _category = 'Food';

  @override
  void initState() {
    super.initState();
    _digits = widget.initialPence > 0 ? '${widget.initialPence}' : '';
  }

  int get _pence => int.tryParse(_digits) ?? 0;

  void _press(String key) {
    HapticFeedback.selectionClick();
    setState(() {
      if (key == 'back') {
        if (_digits.isNotEmpty) _digits = _digits.substring(0, _digits.length - 1);
      } else if (_digits.length < 7) {
        _digits = (_digits + key).replaceFirst(RegExp(r'^0+'), '');
      }
    });
  }

  void _save() {
    final state = context.read<AppState>();
    final pence = _pence;
    state.addSpend(pence, _category, _method);
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Logged ${formatPence(pence)} · $_category')));
  }

  @override
  Widget build(BuildContext context) {
    final safe = context.watch<AppState>().summary().safeTodayPence;
    final after = safe - _pence;
    final amount = formatPence(_pence);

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
                      RoundIconButton(icon: Icons.close_rounded, label: 'Close', onTap: () => Navigator.of(context).pop()),
                      Expanded(child: Text('Add spending', textAlign: TextAlign.center, style: display(22, weight: FontWeight.w600))),
                      const SizedBox(width: 44),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ChunkyCard(
                    color: AppColors.sky,
                    radius: 24,
                    shadow: 5,
                    child: Column(
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(amount, style: display(58)),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          after >= 0
                              ? 'Leaves ${formatPence(after)} to spend today'
                              : "That's ${formatPence(-after)} over today's amount",
                          style: body(14),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 115,
                        child: PillChoice(
                          label: 'Card',
                          selected: _method == PayMethod.card,
                          radius: 999,
                          height: 44,
                          onTap: () => setState(() => _method = PayMethod.card),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 115,
                        child: PillChoice(
                          label: 'Cash',
                          selected: _method == PayMethod.cash,
                          radius: 999,
                          height: 44,
                          onTap: () => setState(() => _method = PayMethod.cash),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text('What was it?', style: body(15, weight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 2.3,
                    children: [
                      for (final c in categoryColours.keys)
                        PillChoice(
                          label: c,
                          selected: _category == c,
                          selectedColor: categoryColour(c),
                          fontSize: 14,
                          onTap: () => setState(() => _category = c),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 2.0,
                    children: [
                      for (final k in const ['1', '2', '3', '4', '5', '6', '7', '8', '9', '00', '0', 'back'])
                        _Key(label: k, onTap: () => _press(k)),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: ChunkyButton(
                label: 'Save $amount · $_category',
                onPressed: _pence > 0 ? _save : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isBack = label == 'back';
    return ChunkyCard(
      radius: 16,
      shadow: 0,
      padding: EdgeInsets.zero,
      onTap: onTap,
      semanticLabel: isBack ? 'Delete' : label,
      child: Center(
        child: isBack
            ? const Icon(Icons.backspace_outlined, color: AppColors.ink)
            : Text(label, style: display(24, weight: FontWeight.w600)),
      ),
    );
  }
}
