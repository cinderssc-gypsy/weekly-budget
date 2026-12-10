import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../budget_engine.dart';
import '../format.dart';
import '../garden.dart';
import '../models.dart';
import '../savings.dart';
import '../theme.dart';
import '../widgets.dart';

Color potColour(SavingsPot p) => AppColors.swatches[p.colorIndex % AppColors.swatches.length];

/// Shows any new badges, a finished challenge and pot milestones in one celebration.
Future<void> celebrate(BuildContext context, {required String title, required String message, Map<String, int> milestonesBefore = const {}}) async {
  final state = context.read<AppState>();
  final extras = <String>[];
  for (final p in state.data.pots) {
    final before = milestonesBefore[p.id];
    final now = potMilestone(p);
    if (before != null && now > before) {
      extras.add(now == 100 ? '${p.name} is in full bloom!' : '${p.name} is $now% of the way!');
    }
  }
  final challenge = state.checkChallenge();
  if (challenge != null) extras.add('Challenge done: $challenge');
  for (final b in state.checkBadges()) {
    extras.add('New badge: ${b.title}');
  }
  if (!context.mounted) return;
  await showCelebration(context, title: title, message: message, extras: extras);
}

Map<String, int> _milestones(AppState s) => {for (final p in s.data.pots) p.id: potMilestone(p)};

Future<int?> askAmount(BuildContext context, {required String title, required String message, int? initial, String action = 'Save'}) {
  final ctrl = TextEditingController(text: initial == null ? '' : penceToInput(initial));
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
            decoration: const InputDecoration(prefixText: '£ ', hintText: '0.00'),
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

/// The Save tab: the garden of savings pots.
class SavingsScreen extends StatefulWidget {
  const SavingsScreen({super.key});

  @override
  State<SavingsScreen> createState() => _SavingsScreenState();
}

class _SavingsScreenState extends State<SavingsScreen> {
  @override
  void initState() {
    super.initState();
    // Celebrate anything earned since last time (e.g. a debt milestone).
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final state = context.read<AppState>();
      final badges = state.checkBadges();
      if (badges.isNotEmpty && mounted) {
        await showCelebration(context,
            title: 'New badge!', message: 'Look what you\'ve earned.', extras: [for (final b in badges) b.title]);
      }
    });
  }

  Future<void> _feed() async {
    final state = context.read<AppState>();
    final before = _milestones(state);
    final total = state.feedPots();
    final streak = feedStreak(state.data, DateTime.now());
    await celebrate(
      context,
      title: 'Pots fed!',
      message: '${formatPence(total)} into your savings. '
          '${streak > 1 ? 'That\'s $streak paydays in a row!' : 'Your garden is growing.'}',
      milestonesBefore: before,
    );
  }

  Future<void> _sweep(int pence) async {
    final state = context.read<AppState>();
    final pots = state.data.pots.where((p) => !potComplete(p)).toList();
    if (pots.isEmpty) return;
    final chosen = pots.length == 1
        ? pots.first.id
        : await showModalBottomSheet<String>(
            context: context,
            backgroundColor: AppColors.cream,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              side: BorderSide(color: AppColors.ink, width: borderWidth),
            ),
            builder: (ctx) => SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Which pot?', style: display(24)),
                    const SizedBox(height: 12),
                    for (final p in pots) ...[
                      ChunkyCard(
                        color: potColour(p),
                        radius: 16,
                        shadow: 0,
                        onTap: () => Navigator.of(ctx).pop(p.id),
                        child: Text(p.name, style: body(16, weight: FontWeight.w800)),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),
              ),
            ),
          );
    if (chosen == null || !mounted) return;
    final before = _milestones(state);
    state.sweepLeftover(chosen, pence);
    await celebrate(context,
        title: 'Swept!', message: '${formatPence(pence)} of leftovers saved instead of slipping away.', milestonesBefore: before);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final data = state.data;
    final now = DateTime.now();
    final pots = data.pots;
    final feed = state.feedNow;
    final feedTotal = feed.values.fold<int>(0, (s, v) => s + v);
    final showFeed = pots.isNotEmpty && feedTotal > 0 && !state.potsFedThisPeriod;
    final sweep = sweepWaiting(data, now);
    final fed = feedStreak(data, now);
    final inBudget = budgetStreak(data, now);
    final word = state.profile.frequency.periodWord;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Row(
          children: [
            Expanded(child: Text('Savings', style: display(28))),
            ChunkyCard(
              color: AppColors.yellow,
              radius: 999,
              shadow: 3,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              onTap: () => showPotSheet(context),
              semanticLabel: 'New savings pot',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.add_rounded, color: AppColors.ink, size: 20),
                  const SizedBox(width: 4),
                  Text('New pot', style: body(15, weight: FontWeight.w800)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (pots.isEmpty)
          ChunkyCard(
            color: AppColors.lilac,
            radius: 24,
            child: Column(
              children: [
                const Sunflower(progress: 0, size: 90),
                const SizedBox(height: 10),
                Text('Plant your first pot', style: display(22, weight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(
                  'Pick something to save for, like Christmas, a holiday or a rainy-day fund. '
                  'Feed it on payday and watch your sunflower grow.',
                  textAlign: TextAlign.center,
                  style: body(15, color: AppColors.quiet, weight: FontWeight.w600, height: 1.45),
                ),
                const SizedBox(height: 14),
                ChunkyButton(label: 'Plant a pot', onPressed: () => showPotSheet(context)),
              ],
            ),
          )
        else ...[
          if (showFeed) ...[
            ChunkyCard(
              color: AppColors.yellow,
              radius: 24,
              shadow: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.wb_sunny_rounded, color: AppColors.ink, size: 30),
                      const SizedBox(width: 8),
                      Expanded(child: Text('Payday! Feed your pots', style: display(22, weight: FontWeight.w600))),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Move ${formatPence(feedTotal)} into your savings in your banking app, then tap below.',
                    style: body(15, height: 1.4),
                  ),
                  const SizedBox(height: 6),
                  for (final p in pots.where((p) => feed.containsKey(p.id)))
                    Text('• ${p.name}: ${formatPence(feed[p.id]!)}', style: body(14, weight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  ChunkyButton(label: "I've moved ${formatPence(feedTotal)}", onPressed: _feed),
                  Center(
                    child: TextButton(
                      onPressed: state.skipFeeding,
                      child: Text('Skip this $word', style: body(14, color: AppColors.quiet, weight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (sweep != null) ...[
            ChunkyCard(
              color: AppColors.sky,
              radius: 22,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('You had ${formatPence(sweep)} left last $word!', style: display(20, weight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text('Sweep it into a pot before it slips away? Move it in your banking app, then tap.',
                      style: body(14, height: 1.4)),
                  const SizedBox(height: 10),
                  ChunkyButton(label: 'Sweep ${formatPence(sweep)} into a pot', color: AppColors.purple, onPressed: () => _sweep(sweep)),
                  Center(
                    child: TextButton(
                      onPressed: state.dismissSweep,
                      child: Text('Not this time', style: body(14, color: AppColors.ink, weight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          ChunkyCard(
            color: AppColors.purple,
            radius: 24,
            shadow: 5,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Saved so far', style: body(15, color: AppColors.white, weight: FontWeight.w800)),
                Text(formatPence(totalSaved(data)), style: display(44, color: AppColors.white)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _StreakChip(icon: Icons.local_fire_department_rounded, text: '$fed ${fed == 1 ? 'payday' : 'paydays'} fed in a row'),
                    _StreakChip(icon: Icons.wb_sunny_rounded, text: '$inBudget ${inBudget == 1 ? word : '${word}s'} with money left'),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Miss one? One a month is forgiven, so your streak keeps going.',
                    style: body(12, color: AppColors.white, weight: FontWeight.w600)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _ChallengeCard(state: state),
          const SizedBox(height: 18),
          SectionHeader('Your garden'),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.66,
            children: [for (final p in pots) _PotCard(pot: p)],
          ),
        ],
        const SizedBox(height: 22),
        SectionHeader('Badges', action: '${data.game.badges.length} of ${badgeList.length}'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [for (final b in badgeList) _Badge(info: b, earned: data.game.badges.containsKey(b.id))],
        ),
      ],
    );
  }
}

class _StreakChip extends StatelessWidget {
  const _StreakChip({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.yellow,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.ink, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: AppColors.ink),
          const SizedBox(width: 4),
          Text(text, style: body(13, weight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final c = state.currentChallenge;
    if (c == null) {
      return ChunkyCard(
        color: AppColors.white,
        radius: 22,
        shadow: 0,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Fancy a challenge this week?', style: display(19, weight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('Totally optional. Pick one for a bit of fun.', style: body(13, color: AppColors.quiet, weight: FontWeight.w600)),
            const SizedBox(height: 10),
            for (final info in challengeList) ...[
              ChunkyCard(
                color: AppColors.lilac,
                radius: 14,
                shadow: 0,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                onTap: () => state.startChallenge(info.id),
                semanticLabel: 'Start challenge: ${info.title}',
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(info.title, style: body(15, weight: FontWeight.w800)),
                          Text(info.description, style: body(13, color: AppColors.quiet, weight: FontWeight.w600)),
                        ],
                      ),
                    ),
                    const Icon(Icons.play_circle_fill_rounded, color: AppColors.purple),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      );
    }
    final info = challengeInfo(c.id);
    final progress = challengeProgress(state.data, c.id, state.summary().period, DateTime.now());
    final done = c.done || progress.done;
    return ChunkyCard(
      color: done ? AppColors.mint : AppColors.white,
      radius: 22,
      shadow: 0,
      child: Row(
        children: [
          Icon(done ? Icons.emoji_events_rounded : Icons.flag_rounded, color: AppColors.ink, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('This week: ${info.title}', style: body(15, weight: FontWeight.w800)),
                Text(progress.text, style: body(14, color: AppColors.quiet, weight: FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PotCard extends StatelessWidget {
  const _PotCard({required this.pot});
  final SavingsPot pot;

  @override
  Widget build(BuildContext context) {
    final saved = potSaved(pot);
    final done = potComplete(pot);
    return ChunkyCard(
      color: done ? AppColors.mint : AppColors.white,
      radius: 20,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PotDetailScreen(potId: pot.id))),
      semanticLabel: '${pot.name}, ${formatPence(saved)} saved',
      child: Column(
        children: [
          Expanded(child: Center(child: Sunflower(progress: potProgress(pot), size: 92, potColour: potColour(pot)))),
          Text(pot.name, style: body(15, weight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(formatPence(saved), style: display(20, weight: FontWeight.w600)),
          ),
          Text(
            done
                ? 'Target reached!'
                : pot.targetPence > 0
                    ? 'of ${formatPence(pot.targetPence)}'
                    : '${formatPence(pot.weeklyPence)} a week',
            style: body(12, color: AppColors.quiet, weight: FontWeight.w700),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.info, required this.earned});
  final BadgeInfo info;
  final bool earned;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '${info.title}: ${info.description}',
      triggerMode: TooltipTriggerMode.tap,
      child: Semantics(
        label: '${info.title}. ${info.description}. ${earned ? 'Earned' : 'Not earned yet'}',
        excludeSemantics: true,
        child: SizedBox(
          width: 76,
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: earned ? AppColors.yellow : AppColors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: earned ? AppColors.ink : AppColors.hint, width: 2.5),
                  boxShadow: earned ? const [BoxShadow(color: AppColors.ink, offset: Offset(2, 2))] : null,
                ),
                child: Icon(earned ? Icons.emoji_events_rounded : Icons.lock_rounded,
                    color: earned ? AppColors.ink : AppColors.hint, size: 26),
              ),
              const SizedBox(height: 4),
              Text(info.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: body(11.5, color: earned ? AppColors.ink : AppColors.quiet, weight: FontWeight.w800)),
            ],
          ),
        ),
      ),
    );
  }
}

/// One pot: its sunflower, progress, deposits, and add / take out.
class PotDetailScreen extends StatelessWidget {
  const PotDetailScreen({super.key, required this.potId});
  final String potId;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final i = state.data.pots.indexWhere((p) => p.id == potId);
    if (i < 0) return const Scaffold();
    final pot = state.data.pots[i];
    final saved = potSaved(pot);
    final done = potComplete(pot);
    final history = [...pot.deposits]..sort((a, b) => b.date.compareTo(a.date));
    final now = DateTime.now();
    int? weeksToGo;
    if (!done && pot.targetPence > 0 && pot.weeklyPence > 0) {
      weeksToGo = ((pot.targetPence - saved) / pot.weeklyPence).ceil();
    }

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Row(
              children: [
                RoundIconButton(icon: Icons.arrow_back_rounded, label: 'Back', onTap: () => Navigator.of(context).pop()),
                const SizedBox(width: 12),
                Expanded(child: Text(pot.name, style: display(26), overflow: TextOverflow.ellipsis)),
                RoundIconButton(icon: Icons.edit_rounded, label: 'Edit', onTap: () => showPotSheet(context, existing: pot)),
              ],
            ),
            const SizedBox(height: 16),
            ChunkyCard(
              color: done ? AppColors.mint : potColour(pot),
              radius: 26,
              shadow: 5,
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Sunflower(progress: potProgress(pot), size: 110, potColour: AppColors.peach),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(done ? 'Full bloom!' : 'Saved', style: body(15, weight: FontWeight.w800)),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(formatPence(saved), style: display(40)),
                        ),
                        if (pot.targetPence > 0)
                          Text('of ${formatPence(pot.targetPence)} (${(potProgress(pot) * 100).floor()}%)',
                              style: body(14, weight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        Text(
                          done
                              ? 'You did it! Time to enjoy it.'
                              : '${formatPence(pot.weeklyPence)} a week'
                                  '${weeksToGo != null ? ' · about $weeksToGo ${weeksToGo == 1 ? 'week' : 'weeks'} to go' : ''}'
                                  '${pot.targetDate != null ? ' · goal ${formatDay(pot.targetDate!)} ${pot.targetDate!.year}' : ''}',
                          style: body(13, weight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (!done && pot.targetPence > 0 && pot.targetDate != null) ...[
              const SizedBox(height: 10),
              Builder(builder: (_) {
                final need = suggestedWeekly(pot.targetPence, saved, now, pot.targetDate!);
                final onTrack = need <= pot.weeklyPence;
                return Text(
                  onTrack
                      ? 'On track to hit your goal by ${formatDay(pot.targetDate!)}.'
                      : 'To hit your goal by ${formatDay(pot.targetDate!)}, it needs ${formatPence(need)} a week. Tap edit to change.',
                  style: body(14, color: AppColors.quiet, weight: FontWeight.w700),
                );
              }),
            ],
            const SizedBox(height: 16),
            ChunkyButton(
              label: 'Add money',
              icon: Icons.add_rounded,
              onPressed: () async {
                final before = _milestones(state);
                final pence = await askAmount(context,
                    title: 'Add to ${pot.name}', message: 'Moved some extra into savings? Nice! How much?', action: 'Add');
                if (pence == null || pence <= 0 || !context.mounted) return;
                state.addToPot(pot.id, pence, DepositKind.extra);
                await celebrate(context, title: 'Lovely!', message: '${formatPence(pence)} added to ${pot.name}.', milestonesBefore: before);
              },
            ),
            const SizedBox(height: 10),
            ChunkyButton(
              label: 'Take money out',
              color: AppColors.white,
              textColor: AppColors.ink,
              onPressed: saved <= 0
                  ? null
                  : () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final pence = await askAmount(context,
                          title: 'Take out of ${pot.name}',
                          message: "That's what savings are for. How much are you using?",
                          action: 'Take out');
                      if (pence == null || pence <= 0) return;
                      state.addToPot(pot.id, -(pence > saved ? saved : pence), DepositKind.withdraw);
                      messenger.showSnackBar(const SnackBar(content: Text('Done. Your savings did their job!')));
                    },
            ),
            const SizedBox(height: 20),
            SectionHeader('History'),
            if (history.isEmpty)
              Text('Nothing yet. Feed it on payday, or tap Add money.', style: body(15, color: AppColors.quiet))
            else
              for (final d in history)
                Dismissible(
                  key: ValueKey(d.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 16),
                    color: AppColors.peach,
                    child: const Icon(Icons.delete_rounded, color: AppColors.ink),
                  ),
                  onDismissed: (_) => state.removeDeposit(pot.id, d.id),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Icon(_depositIcon(d.kind), color: AppColors.purple, size: 20),
                        const SizedBox(width: 8),
                        Expanded(child: Text('${formatDay(d.date)} · ${_depositLabel(d.kind)}', style: body(15))),
                        Text(d.pence >= 0 ? '+${formatPence(d.pence)}' : formatPence(d.pence), style: body(15, weight: FontWeight.w800)),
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

IconData _depositIcon(DepositKind k) => switch (k) {
      DepositKind.feed => Icons.wb_sunny_rounded,
      DepositKind.sweep => Icons.cleaning_services_rounded,
      DepositKind.extra => Icons.add_circle_rounded,
      DepositKind.withdraw => Icons.remove_circle_rounded,
    };

String _depositLabel(DepositKind k) => switch (k) {
      DepositKind.feed => 'Payday',
      DepositKind.sweep => 'Leftovers',
      DepositKind.extra => 'Extra',
      DepositKind.withdraw => 'Taken out',
    };

/// Add or edit a savings pot.
Future<void> showPotSheet(BuildContext context, {SavingsPot? existing}) async {
  final state = context.read<AppState>();
  final navigator = Navigator.of(context);
  final result = await showModalBottomSheet<_PotResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cream,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      side: BorderSide(color: AppColors.ink, width: borderWidth),
    ),
    builder: (_) => _PotSheet(existing: existing, newId: state.newId),
  );
  if (result == null) return;
  if (result.deleted) {
    state.deletePot(existing!.id);
    navigator.popUntil((r) => r.isFirst);
  } else {
    state.savePot(result.pot!);
    final badges = state.checkBadges();
    if (badges.isNotEmpty && context.mounted) {
      await showCelebration(context,
          title: existing == null ? 'Pot planted!' : 'Saved', message: 'Feed it on payday and watch it grow.',
          extras: [for (final b in badges) 'New badge: ${b.title}']);
    }
  }
}

class _PotResult {
  const _PotResult(this.pot, this.deleted);
  final SavingsPot? pot;
  final bool deleted;
}

class _PotSheet extends StatefulWidget {
  const _PotSheet({this.existing, required this.newId});
  final SavingsPot? existing;
  final String Function() newId;

  @override
  State<_PotSheet> createState() => _PotSheetState();
}

class _PotSheetState extends State<_PotSheet> {
  late final TextEditingController _name;
  late final TextEditingController _target;
  late final TextEditingController _weekly;
  DateTime? _date;
  late int _colorIndex;

  static const _ideas = ['Christmas', 'Holiday', 'Rainy day', 'Birthdays', 'Car', 'New phone'];

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    _name = TextEditingController(text: p?.name ?? '');
    _target = TextEditingController(text: p == null || p.targetPence == 0 ? '' : penceToInput(p.targetPence));
    _weekly = TextEditingController(text: p == null ? '' : penceToInput(p.weeklyPence));
    _date = p?.targetDate;
    _colorIndex = p?.colorIndex ?? DateTime.now().millisecond % AppColors.swatches.length;
  }

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    _weekly.dispose();
    super.dispose();
  }

  int get _saved => widget.existing == null ? 0 : potSaved(widget.existing!);

  int? get _suggestion {
    final t = parsePence(_target.text);
    if (t == null || t <= 0 || _date == null) return null;
    return suggestedWeekly(t, _saved, DateTime.now(), _date!);
  }

  SavingsPot? get _draft {
    final name = _name.text.trim();
    final weekly = parsePence(_weekly.text) ?? 0;
    final target = parsePence(_target.text) ?? 0;
    if (name.isEmpty || weekly < 0 || target < 0) return null;
    final e = widget.existing;
    if (e == null) {
      return SavingsPot(
        id: widget.newId(),
        name: name,
        weeklyPence: weekly,
        targetPence: target,
        targetDate: _date,
        colorIndex: _colorIndex,
      );
    }
    return e.copyWith(
      name: name,
      weeklyPence: weekly,
      targetPence: target,
      targetDate: _date,
      clearDate: _date == null,
      colorIndex: _colorIndex,
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime(now.year, now.month + 3, now.day),
      firstDate: addDays(now, 7),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final suggestion = _suggestion;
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
                  Expanded(child: Text(widget.existing == null ? 'Plant a pot' : 'Edit pot', style: display(26))),
                  RoundIconButton(icon: Icons.close_rounded, label: 'Close', onTap: () => Navigator.of(context).pop()),
                ],
              ),
              const SizedBox(height: 14),
              _label('Saving for'),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                style: body(17),
                decoration: const InputDecoration(hintText: 'e.g. Christmas'),
                onChanged: (_) => setState(() {}),
              ),
              if (widget.existing == null) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final idea in _ideas)
                      ActionChip(
                        label: Text(idea, style: body(13)),
                        backgroundColor: AppColors.white,
                        side: const BorderSide(color: AppColors.ink, width: 1.5),
                        onPressed: () => setState(() => _name.text = idea),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              _label('Target (optional)'),
              _money(_target, 'No target'),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(_date == null ? 'No date' : 'By ${formatDay(_date!)} ${_date!.year}',
                        style: body(15, weight: FontWeight.w800)),
                  ),
                  TextButton(
                    onPressed: _pickDate,
                    child: Text(_date == null ? 'Add a date' : 'Change', style: body(15, color: AppColors.purple, weight: FontWeight.w800)),
                  ),
                  if (_date != null)
                    TextButton(
                      onPressed: () => setState(() => _date = null),
                      child: Text('Remove', style: body(15, color: AppColors.quiet, weight: FontWeight.w800)),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              _label('Feed it each week'),
              _money(_weekly, 'e.g. 5.00'),
              if (suggestion != null) ...[
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: () => setState(() => _weekly.text = penceToInput(suggestion)),
                  icon: const Icon(Icons.auto_awesome_rounded, color: AppColors.purple),
                  label: Text('Use ${formatPence(suggestion)} a week to hit it on time',
                      style: body(14, color: AppColors.purple, weight: FontWeight.w800)),
                ),
              ],
              const SizedBox(height: 4),
              Text('This comes out of your spending money each week, never your bill money.',
                  style: body(13, color: AppColors.quiet, weight: FontWeight.w600)),
              const SizedBox(height: 14),
              _label('Flowerpot colour'),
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
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.ink, width: _colorIndex == i ? 3.5 : 2),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 20),
              ChunkyButton(
                label: widget.existing == null ? 'Plant it' : 'Save',
                onPressed: draft == null ? null : () => Navigator.of(context).pop(_PotResult(draft, false)),
              ),
              if (widget.existing != null)
                TextButton(
                  onPressed: () => Navigator.of(context).pop(const _PotResult(null, true)),
                  child: Text('Delete this pot', style: body(15, color: AppColors.quiet, weight: FontWeight.w800)),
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

  Widget _money(TextEditingController c, String hint) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        style: display(22, weight: FontWeight.w600),
        decoration: InputDecoration(hintText: hint, prefixText: '£ '),
        onChanged: (_) => setState(() {}),
      );
}
