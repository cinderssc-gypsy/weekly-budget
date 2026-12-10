import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../budget_engine.dart';
import '../debts.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'bill_sheet.dart';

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
    final billsByDay = <int, List<Bill>>{};
    var monthTotal = 0;
    for (final b in budgetBills(state.data)) {
      for (final d in billDatesInMonth(b, y, m)) {
        billsByDay.putIfAbsent(d.day, () => []).add(b);
        monthTotal += b.amountPence;
      }
    }

    final leading = DateTime(y, m, 1).weekday - 1;
    final days = daysInMonth(y, m);
    final cells = leading + days;
    final rows = (cells / 7).ceil();
    final selectedBills = _selected.month == m ? (billsByDay[_selected.day] ?? <Bill>[]) : <Bill>[];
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
                    Text('${formatPence(monthTotal)} of bills · ${paydays.length} paydays',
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
                  Expanded(child: _cell(r * 7 + c - leading + 1, days, paydays, billsByDay, today)),
              ],
            ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _legendDot(AppColors.mint, 'Payday'),
              const SizedBox(width: 16),
              _legendDot(AppColors.pink, 'Bill'),
            ],
          ),
          const Divider(color: AppColors.ink, thickness: 1.5, height: 24),
          Text(formatDay(_selected), style: body(15, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          if (selectedIsPayday)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  const IconBadge(icon: Icons.payments_rounded, color: AppColors.mint, size: 32),
                  const SizedBox(width: 10),
                  Expanded(child: Text('Payday!', style: body(15))),
                  Text(formatPence(profile.usualPayPence), style: display(16, weight: FontWeight.w600)),
                ],
              ),
            ),
          for (final b in selectedBills)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  IconBadge(icon: billIcon(b), color: billColour(b), size: 32),
                  const SizedBox(width: 10),
                  Expanded(child: Text(b.name, style: body(15))),
                  Text(formatPence(b.amountPence), style: display(16, weight: FontWeight.w600)),
                ],
              ),
            ),
          if (!selectedIsPayday && selectedBills.isEmpty)
            Text('Nothing on this day.', style: body(14, color: AppColors.quiet, weight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _cell(int day, int days, Set<int> paydays, Map<int, List<Bill>> billsByDay, DateTime today) {
    if (day < 1 || day > days) return const SizedBox(height: 46);
    final date = DateTime(_month.year, _month.month, day);
    final isPayday = paydays.contains(day);
    final isToday = date == today;
    final isSelected = date == _selected;
    final dayBills = billsByDay[day] ?? const <Bill>[];

    final label = StringBuffer(formatDay(date));
    if (isPayday) label.write(', payday');
    for (final b in dayBills) {
      label.write(', ${b.name} ${formatPence(b.amountPence)}');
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
                  border: isSelected || isToday
                      ? Border.all(color: isSelected ? AppColors.purple : AppColors.ink, width: isSelected ? 2.5 : 1.5)
                      : null,
                ),
                child: Text('$day', style: body(13, weight: isPayday || isToday ? FontWeight.w800 : FontWeight.w600)),
              ),
              const SizedBox(height: 3),
              SizedBox(
                height: 6,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final b in dayBills.take(3))
                      Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: billColour(b),
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.ink, width: 0.8),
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

  Widget _legendDot(Color colour, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: colour,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.ink, width: 1.2),
            ),
          ),
          const SizedBox(width: 6),
          Text(label, style: body(13, color: AppColors.quiet)),
        ],
      );
}
