import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'pay_calculator_screen.dart';
import 'paydays_screen.dart';
import 'setup_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _copyBackup(BuildContext context) async {
    final state = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: state.exportBackup()));
    messenger.showSnackBar(const SnackBar(
      content: Text('Backup copied. Paste it somewhere safe, like a note or an email to yourself.'),
    ));
  }

  Future<void> _restore(BuildContext context) async {
    final state = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Restore a backup', style: display(24)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Paste your backup text below. This replaces everything in the app.',
                style: body(15, color: AppColors.quiet, weight: FontWeight.w600, height: 1.4)),
            const SizedBox(height: 12),
            TextField(controller: ctrl, maxLines: 4, style: body(13, weight: FontWeight.w600)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('Cancel', style: body(15, color: AppColors.quiet))),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('Restore', style: body(16, color: AppColors.purple, weight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final success = state.importBackup(ctrl.text);
    messenger.showSnackBar(SnackBar(
      content: Text(success ? 'Backup restored!' : "That doesn't look like a backup. Nothing was changed."),
    ));
  }

  Future<void> _startOver(BuildContext context) async {
    final state = context.read<AppState>();
    final navigator = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Start over?', style: display(24)),
        content: Text('This deletes your pay details, bills and spending from this phone. It cannot be undone.',
            style: body(15, color: AppColors.quiet, weight: FontWeight.w600, height: 1.4)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('Keep everything', style: body(15, color: AppColors.purple, weight: FontWeight.w800))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text('Delete it all', style: body(15, color: AppColors.quiet))),
        ],
      ),
    );
    if (ok != true) return;
    navigator.popUntil((r) => r.isFirst);
    state.resetAll();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (!state.isSetUp) return const Scaffold();
    final p = state.profile;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Row(
              children: [
                RoundIconButton(icon: Icons.arrow_back_rounded, label: 'Back', onTap: () => Navigator.of(context).pop()),
                const SizedBox(width: 12),
                Text('Settings', style: display(28)),
              ],
            ),
            const SizedBox(height: 20),
            ChunkyCard(
              color: AppColors.mint,
              radius: 22,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Your pay', style: display(20, weight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  _row('Paid', '${p.frequency.label}, on ${weekdayLong(p.anchorPayday.weekday)}s'),
                  _row('Usual pay', formatPence(p.usualPayPence)),
                  _row('General savings', '${formatPence(p.weeklySavingsPence)} a week'),
                  const SizedBox(height: 12),
                  ChunkyButton(
                    label: 'Paydays',
                    icon: Icons.calendar_month_rounded,
                    color: AppColors.white,
                    textColor: AppColors.ink,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const PaydaysScreen()),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ChunkyButton(
                    label: 'Pay calculator',
                    icon: Icons.calculate_rounded,
                    color: AppColors.yellow,
                    textColor: AppColors.ink,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const PayCalculatorScreen()),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ChunkyButton(
                    label: 'Change pay details',
                    color: AppColors.white,
                    textColor: AppColors.ink,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SetupScreen(editing: true)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            ChunkyCard(
              color: AppColors.sky,
              radius: 22,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Backup', style: display(20, weight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Text(
                    'Everything lives only on this phone. Copy a backup now and then, and keep it somewhere safe.',
                    style: body(14, weight: FontWeight.w600, height: 1.4),
                  ),
                  const SizedBox(height: 12),
                  ChunkyButton(label: 'Copy backup', color: AppColors.white, textColor: AppColors.ink, icon: Icons.copy_rounded, onPressed: () => _copyBackup(context)),
                  const SizedBox(height: 10),
                  ChunkyButton(label: 'Restore a backup', color: AppColors.white, textColor: AppColors.ink, icon: Icons.restore_rounded, onPressed: () => _restore(context)),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Center(
              child: TextButton(
                onPressed: () => _startOver(context),
                child: Text('Start over', style: body(15, color: AppColors.quiet, weight: FontWeight.w800)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(child: Text(label, style: body(15, color: AppColors.ink, weight: FontWeight.w600))),
            Text(value, style: body(15, weight: FontWeight.w800)),
          ],
        ),
      );
}
