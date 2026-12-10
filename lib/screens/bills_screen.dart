import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../budget_engine.dart';
import '../debts.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'bill_calendar.dart';
import 'bill_pot_screen.dart';
import 'bill_sheet.dart';

class BillsScreen extends StatelessWidget {
  const BillsScreen({super.key});

  Future<void> _open(BuildContext context, [String? id]) async {
    final state = context.read<AppState>();
    final existing = id == null ? null : state.data.bills.firstWhere((b) => b.id == id);
    final result = await showBillSheet(context, existing: existing, newId: state.newId);
    if (result == null) return;
    if (result.deleted) {
      state.deleteBill(existing!.id);
    } else {
      state.saveBill(result.bill!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final bills = [...state.data.bills]..sort((a, b) => weeklyAmountPence(b).compareTo(weeklyAmountPence(a)));
    final weekly = weeklyBillsPence(budgetBills(state.data));
    final debtWeekly = weekly - weeklyBillsPence(bills);
    final weeks = state.profile.frequency.days ~/ 7;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Row(
          children: [
            Expanded(child: Text('Bills', style: display(28))),
            ChunkyCard(
              color: AppColors.yellow,
              radius: 999,
              shadow: 3,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              onTap: () => _open(context),
              semanticLabel: 'Add bill',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.add_rounded, color: AppColors.ink, size: 20),
                  const SizedBox(width: 4),
                  Text('Add bill', style: body(15, weight: FontWeight.w800)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ChunkyCard(
          color: AppColors.purple,
          radius: 24,
          shadow: 5,
          padding: EdgeInsets.zero,
          child: Stack(
            children: [
              Positioned(
                right: -26,
                bottom: -36,
                child: Container(
                  width: 110,
                  height: 110,
                  decoration: const BoxDecoration(color: AppColors.mint, shape: BoxShape.circle),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Tucked away each payday', style: body(15, color: AppColors.white, weight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(formatPence(weekly * weeks), style: display(44, color: AppColors.white)),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.only(right: 80),
                      child: Text(
                          debtWeekly > 0
                              ? 'Includes ${formatPence(debtWeekly * weeks)} for debt payments. Big bills split into bite-size weekly bits.'
                              : 'Big bills split into bite-size weekly bits. No scary weeks.',
                          style: body(14, color: AppColors.white, height: 1.4)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ChunkyCard(
          color: AppColors.mint,
          radius: 18,
          shadow: 3,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BillPotScreen())),
          semanticLabel: 'Check every bill gets paid on time',
          child: Row(
            children: [
              const Icon(Icons.event_available_rounded, color: AppColors.ink),
              const SizedBox(width: 10),
              Expanded(child: Text('Check every bill gets paid on time', style: body(15, weight: FontWeight.w800))),
              const Icon(Icons.chevron_right_rounded, color: AppColors.ink),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const BillCalendar(),
        const SizedBox(height: 18),
        SectionHeader('All bills'),
        const SizedBox(height: 6),
        if (bills.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              children: [
                const Coin(size: 90),
                const SizedBox(height: 12),
                Text('No bills yet', style: display(22, weight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text('Add rent, phone, energy and so on.', style: body(15, color: AppColors.quiet)),
              ],
            ),
          )
        else ...[
          for (final b in bills) ...[
            BillRow(bill: b, onTap: () => _open(context, b.id)),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 4),
          Text('Weekly amount = monthly bill × 12 ÷ 52, or yearly bill ÷ 52.',
              style: body(13, color: AppColors.quiet, weight: FontWeight.w600)),
        ],
      ],
    );
  }
}
