import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets.dart';
import '../year_summary.dart';

/// Running totals for the year: pay in, bills, debt payments, spending.
class YearScreen extends StatefulWidget {
  const YearScreen({super.key});

  @override
  State<YearScreen> createState() => _YearScreenState();
}

class _YearScreenState extends State<YearScreen> {
  bool _taxYear = false;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final y = yearSummary(state.data, DateTime.now(), taxYear: _taxYear);
    final title = _taxYear
        ? 'Tax year ${y.yearStart.year}/${(y.yearStart.year + 1) % 100}'
        : '${y.yearStart.year} so far';

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Text('Year so far', style: display(28)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: PillChoice(
                label: 'Calendar year',
                selected: !_taxYear,
                height: 42,
                fontSize: 14,
                onTap: () => setState(() => _taxYear = false),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PillChoice(
                label: 'Tax year',
                selected: _taxYear,
                height: 42,
                fontSize: 14,
                onTap: () => setState(() => _taxYear = true),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ChunkyCard(
          color: AppColors.purple,
          radius: 24,
          shadow: 5,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: body(15, color: AppColors.white, weight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text('Paid in', style: body(14, color: AppColors.white, weight: FontWeight.w600)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(formatPence(y.payPence), style: display(46, color: AppColors.white)),
              ),
              Text(
                '${y.paydays} ${y.paydays == 1 ? 'payday' : 'paydays'}'
                '${y.startedPartWay ? ' since you started on ${formatDay(y.from)}' : ''}',
                style: body(14, color: AppColors.white, weight: FontWeight.w600),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.45,
          children: [
            _Total(label: 'Bills paid', pence: y.billsPence, colour: AppColors.pink, icon: Icons.receipt_long_rounded),
            _Total(label: 'Debt paid off', pence: y.debtPence, colour: AppColors.sky, icon: Icons.trending_down_rounded),
            _Total(label: 'Spending', pence: y.spendingPence, colour: AppColors.peach, icon: Icons.shopping_basket_rounded),
            _Total(label: "What's left", pence: y.leftPence, colour: AppColors.mint, icon: Icons.savings_rounded),
          ],
        ),
        if (y.savingsPence > 0) ...[
          const SizedBox(height: 10),
          Text('Your plan puts ${formatPence(y.savingsPence)} into savings over these paydays.',
              style: body(14, color: AppColors.quiet, weight: FontWeight.w700)),
        ],
        const SizedBox(height: 20),
        SectionHeader('Month by month'),
        const SizedBox(height: 6),
        for (final m in y.months.reversed) ...[
          _MonthCard(m: m),
          const SizedBox(height: 10),
        ],
        Text(
          'Pay uses your usual pay, or the amount you set for that week. Bills are counted on their due dates. '
          'Debt payments and spending are what you logged.',
          style: body(13, color: AppColors.quiet, weight: FontWeight.w600, height: 1.4),
        ),
      ],
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.label, required this.pence, required this.colour, required this.icon});
  final String label;
  final int pence;
  final Color colour;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return ChunkyCard(
      color: colour,
      radius: 20,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.ink, size: 22),
              const SizedBox(width: 6),
              Expanded(child: Text(label, style: body(14, weight: FontWeight.w800), overflow: TextOverflow.ellipsis)),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(formatPence(pence), style: display(26, weight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({required this.m});
  final MonthTotals m;

  @override
  Widget build(BuildContext context) {
    final out = m.billsPence + m.debtPence + m.spendingPence;
    final max = m.payPence > out ? m.payPence : out;
    return ChunkyCard(
      radius: 18,
      shadow: 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('${monthLong(m.month)} ${m.year}', style: display(18, weight: FontWeight.w600))),
              Text(
                m.leftPence >= 0 ? '+${formatPence(m.leftPence)}' : formatPence(m.leftPence),
                style: body(15, color: m.leftPence >= 0 ? AppColors.purple : AppColors.quiet, weight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _bar('Pay', m.payPence, max, AppColors.mint),
          _bar('Bills', m.billsPence, max, AppColors.pink),
          _bar('Debts', m.debtPence, max, AppColors.sky),
          _bar('Spending', m.spendingPence, max, AppColors.peach),
        ],
      ),
    );
  }

  Widget _bar(String label, int pence, int max, Color colour) {
    final f = max <= 0 ? 0.0 : pence / max;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(width: 72, child: Text(label, style: body(13, weight: FontWeight.w700))),
          Expanded(
            child: Container(
              height: 12,
              decoration: BoxDecoration(
                color: AppColors.cream,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.ink, width: 1.5),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: f > 1 ? 1.0 : f,
                    heightFactor: 1,
                    child: Container(color: colour),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 86,
            child: Text(formatPence(pence), textAlign: TextAlign.right, style: body(13, weight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}
