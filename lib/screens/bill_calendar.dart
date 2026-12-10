import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../budget_engine.dart';
import '../debts.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets.dart';

/// A month calendar showing paydays (mint) and bills (coloured dots).
/// Tap a day to see what's on it.
class BillCalendar extends StatefulWidget {
  const BillCalendar({super.key});

  @override
  State<BillCalendar> createState() => _BillCalendarState();
}

class _BillCalendarState extends State<BillCalendar> {
  late DateTime _month;
  late DateTime _selected;

  @override
  void initState() {
    super.initState();
    final today = dateOnly(DateTime.now());
    _month = DateTime(today.year, today.month, 1);
    _selected = today;
  }

  void _changeMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta, 1);
      final today = dateOnly(DateTime.now());
      _selected = (today.year == _month.year && today.month == _month.month) ? today : _month;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final profile = state.profile;
    final y = _month.year, m = _month.month;
    final today = dateOnly(DateTime.now());

    final paydays = paydaysInMonth(profile, y, m).map((d) => d.day).toSet();
    final byDay = <int, List<_Entry>>{};
    var billTotal = 0, debtTotal = 0;
    for (final b in state.data.bills) {
      for (final d in billDatesInMonth(b, y, m)) {
        byDay.putIfAbsent(d.day, () => []).add(_Entry(false, b.name, b.amountPence));
        billTotal += b.amountPence;
      }
    }
    for (final debt in state.data.debts) {
      final b = debtAsBill(debt);
      if (b == null) continue;
      for (final d in billDatesInMonth(b, y, m)) {
        byDay.putIfAbsent(d.day, () => []).add(_Entry(true, debt.name, b.amountPence));
        debtTotal += b.amountPence;
      }
    }

    final leading = DateTime(y, m, 1).weekday - 1;
    final days = daysInMonth(y, m);
    final cells = leading + days;
    final rows = (cells / 7).ceil();
    final selectedItems = _selected.month == m ? (byDay[_selected.day] ?? <_Entry>[]) : <_Entry>[];
    final selectedIsPayday = _selected.month == m && paydays.contains(_selected.day);

    return ChunkyCard(
      color: AppColors.white,
      radius: 24,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => _changeMonth(-1),
                icon: const Icon(Icons.chevron_left_rounded, color: AppColors.ink),
                tooltip: 'Previous month',
              ),
              Expanded(
                child: Column(
                  children: [
                    Text('${monthLong(m)} $y', style: display(20, weight: FontWeight.w600)),
                    Text(
                        '${formatPence(billTotal)} bills'
                        '${debtTotal > 0 ? ' · ${formatPence(debtTotal)} debts' : ''}'
                        ' · ${paydays.length} paydays',
                        style: body(13, color: AppColors.quiet, weight: FontWeight.w700)),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _changeMonth(1),
                icon: const Icon(Icons.chevron_right_rounded, color: AppColors.ink),
                tooltip: 'Next month',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var d = 1; d <= 7; d++)
                Expanded(
                  child: Center(
                    child: Text(weekdayShort(d).substring(0, 1),
                        style: body(12, color: AppColors.quiet, weight: FontWeight.w800)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          for (var r = 0; r < rows; r++)
            Row(
              children: [
                for (var c = 0; c < 7; c++)
                  Expanded(child: _cell(r * 7 + c - leading + 1, days, paydays, byDay, today)),
              ],
            ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _legend(AppColors.mint, 'Payday', big: true),
              const SizedBox(width: 14),
              _legend(AppColors.pink, 'Bill'),
              const SizedBox(width: 14),
              _legend(AppColors.sky, 'Debt payment', square: true),
            ],
          ),
          const Divider(color: AppColors.ink, thickness: 1.5, height: 24),
          Text(formatDay(_selected), style: body(15, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          if (selectedIsPayday)
            _detail(AppColors.mint, Icons.payments_rounded, 'Payday', 'Payday', formatPence(profile.usualPayPence)),
          for (final e in selectedItems)
            e.debt
                ? _detail(AppColors.sky, Icons.trending_down_rounded, e.name, 'Debt payment', formatPence(e.pence))
                : _detail(AppColors.pink, Icons.receipt_long_rounded, e.name, 'Bill', formatPence(e.pence)),
          if (!selectedIsPayday && selectedItems.isEmpty)
            Text('Nothing on this day.', style: body(14, color: AppColors.quiet, weight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _cell(int day, int days, Set<int> paydays, Map<int, List<_Entry>> byDay, DateTime today) {
    if (day < 1 || day > days) return const SizedBox(height: 46);
    final date = DateTime(_month.year, _month.month, day);
    final isPayday = paydays.contains(day);
    final isToday = date == today;
    final isSelected = date == _selected;
    final items = byDay[day] ?? const <_Entry>[];

    final label = StringBuffer(formatDay(date));
    if (isPayday) label.write(', payday');
    for (final e in items) {
      label.write(', ${e.debt ? 'debt payment' : 'bill'} ${e.name} ${formatPence(e.pence)}');
    }

    return Semantics(
      button: true,
      selected: isSelected,
      label: label.toString(),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _selected = date),
        child: SizedBox(
          height: 46,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isPayday ? AppColors.mint : (isSelected ? AppColors.lilac : null),
                  shape: BoxShape.circle,
                  border: isSelected
                      ? Border.all(color: AppColors.purple, width: 2.5)
                      : (isPayday || isToday ? Border.all(color: AppColors.ink, width: 1.5) : null),
                ),
                child: Text('$day', style: body(13, weight: isPayday || isToday ? FontWeight.w800 : FontWeight.w600)),
              ),
              const SizedBox(height: 3),
              SizedBox(
                height: 7,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final e in items.take(4))
                      Container(
                        width: 7,
                        height: 7,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: e.debt ? AppColors.sky : AppColors.pink,
                          shape: e.debt ? BoxShape.rectangle : BoxShape.circle,
                          borderRadius: e.debt ? BorderRadius.circular(1.5) : null,
                          border: Border.all(color: AppColors.ink, width: 0.9),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _legend(Color colour, String label, {bool square = false, bool big = false}) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: big ? 14 : 11,
            height: big ? 14 : 11,
            decoration: BoxDecoration(
              color: colour,
              shape: square ? BoxShape.rectangle : BoxShape.circle,
              borderRadius: square ? BorderRadius.circular(2) : null,
              border: Border.all(color: AppColors.ink, width: 1.2),
            ),
          ),
          const SizedBox(width: 5),
          Text(label, style: body(12, color: AppColors.quiet)),
        ],
      );

  Widget _detail(Color colour, IconData icon, String name, String tag, String amount) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: [
            IconBadge(icon: icon, color: colour, size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: body(15)),
                  Text(tag, style: body(12, color: AppColors.quiet, weight: FontWeight.w700)),
                ],
              ),
            ),
            Text(amount, style: display(16, weight: FontWeight.w600)),
          ],
        ),
      );
}

class _Entry {
  const _Entry(this.debt, this.name, this.pence);
  final bool debt;
  final String name;
  final int pence;
}
