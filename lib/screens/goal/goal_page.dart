// goal_page.dart
//
// Onglet « Objectif » :
//  - sans objectif en cours : formulaire de création (juz + durée) ;
//  - avec un objectif en cours : avancement, extrait du jour, abandon ;
//  - dans les deux cas : l'historique des objectifs passés.
//
// La lecture de l'extrait se fait dans goal_read_page.dart.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_journey/models/goal.dart';
import 'package:quran_journey/models/juz.dart';
import 'package:quran_journey/models/surah.dart';
import 'package:quran_journey/providers/goal_provider.dart';
import 'package:quran_journey/providers/quran_provider.dart';
import 'package:quran_journey/utils/goal_format.dart';
import 'package:quran_journey/utils/goal_planner.dart';

// Couleurs de l'app (les mêmes que dans les autres écrans).
const _night = Color(0xFF0D1B2A);
const _card = Color(0xFF1A2E42);
const _border = Color(0xFF243D56);
const _gold = Color(0xFFD4A84B);
const _text = Color(0xFFE8DCC8);
const _muted = Color(0xFF8A9BAD);
const _green = Color(0xFF3A9E8E);
const _orange = Color(0xFFE0794F);

String _today() => DateTime.now().toIso8601String().substring(0, 10);

Color _paceColor(GoalPace pace) {
  switch (pace) {
    case GoalPace.done:
    case GoalPace.ahead:
      return _green;
    case GoalPace.onTrack:
      return _gold;
    case GoalPace.behind:
      return _orange;
  }
}

class GoalPage extends ConsumerWidget {
  const GoalPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // `.value` garde la dernière donnée connue pendant un rechargement : l'écran
    // ne clignote pas à chaque verset coché.
    final goalAsync = ref.watch(goalProvider);
    final goalState = goalAsync.value;
    final surahs = ref.watch(quranProvider).value;
    final juzData = ref.watch(juzHizbProvider).value;

    Widget body;
    if (goalState == null && goalAsync.hasError) {
      body = Center(child: Text('Erreur : ${goalAsync.error}'));
    } else if (goalState == null || surahs == null || juzData == null) {
      body = const Center(child: CircularProgressIndicator(color: _gold));
    } else if (goalState.hasActiveGoal) {
      body = _ActiveView(
        state: goalState,
        surahs: surahs,
        onAbandon: () => ref.read(goalProvider.notifier).abandonGoal(),
        onMore: () => ref.read(goalProvider.notifier).extendTodayExtract(),
      );
    } else {
      body = _CreateView(
        surahs: surahs,
        juzList: juzData.juzList,
        history: goalState.history,
        onCreate: (juz, days) => ref
            .read(goalProvider.notifier)
            .createGoal(juz: juz, days: days),
      );
    }

    return Scaffold(
      backgroundColor: _night,
      appBar: AppBar(
        backgroundColor: _card,
        automaticallyImplyLeading: false,
        elevation: 0,
        title: const Text(
          'Objectif',
          style: TextStyle(
            fontFamily: 'CormorantGaramond',
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: _gold,
          ),
        ),
      ),
      body: body,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Sans objectif : création
// ─────────────────────────────────────────────────────────────────────────

class _CreateView extends StatefulWidget {
  final List<Surah> surahs;
  final List<Juz> juzList;
  final List<Goal> history;
  final Future<void> Function(List<int> juz, int days) onCreate;

  const _CreateView({
    required this.surahs,
    required this.juzList,
    required this.history,
    required this.onCreate,
  });

  @override
  State<_CreateView> createState() => _CreateViewState();
}

class _CreateViewState extends State<_CreateView> {
  // Durées proposées en un geste (tu fixes souvent 3 semaines à 1 mois).
  static const _presets = [
    ('1 jour', 1),
    ('1 semaine', 7),
    ('2 semaines', 14),
    ('3 semaines', 21),
    ('1 mois', 30),
  ];

  final Set<int> _selected = {};
  int _days = 21;
  bool _busy = false;

  List<int> get _sortedSelection => _selected.toList()..sort();

  /// Nombre de versets des juz choisis (0 si le calcul est impossible).
  int _verseCount() {
    if (_selected.isEmpty) return 0;
    try {
      return GoalPlanner.buildSequence(
        surahs: widget.surahs,
        juzList: widget.juzList,
        selectedJuz: _selected,
      ).length;
    } catch (_) {
      return 0;
    }
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      await widget.onCreate(_sortedSelection, _days);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final justCompleted = widget.history.isNotEmpty &&
            widget.history.first.status == GoalStatus.completed &&
            widget.history.first.closedDate == _today()
        ? widget.history.first
        : null;

    final today = _today();
    final end = GoalPlanner.endDateFor(today, _days);
    final verses = _verseCount();
    final canStart = _selected.isNotEmpty && !_busy;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (justCompleted != null) ...[
            _CompletedBanner(goal: justCompleted),
            const SizedBox(height: 20),
          ],
          const Text(
            'Nouvel objectif',
            style: TextStyle(
              fontFamily: 'CormorantGaramond',
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: _text,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Choisis les juz à lire et la durée. L\'app te propose chaque jour '
            'la part à lire.',
            style: TextStyle(
                fontFamily: 'Nunito', fontSize: 13, color: _muted, height: 1.4),
          ),
          const SizedBox(height: 22),
          const _SectionTitle('Juz à lire'),
          const SizedBox(height: 10),
          _JuzGrid(
            selected: _selected,
            onToggle: (n) => setState(() {
              _selected.contains(n) ? _selected.remove(n) : _selected.add(n);
            }),
          ),
          const SizedBox(height: 22),
          const _SectionTitle('Durée'),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, days) in _presets)
                ChoiceChip(
                  label: Text(label),
                  selected: _days == days,
                  onSelected: (_) => setState(() => _days = days),
                  selectedColor: _gold,
                  backgroundColor: _card,
                  side: const BorderSide(color: _border),
                  showCheckmark: false,
                  labelStyle: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _days == days ? _night : _text,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Slider(
                  value: _days.toDouble(),
                  min: 1,
                  max: 31,
                  divisions: 30,
                  activeColor: _gold,
                  inactiveColor: _border,
                  onChanged: (v) => setState(() => _days = v.round()),
                ),
              ),
              SizedBox(
                width: 78,
                child: Text(
                  GoalFormat.durationLabel(_days),
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _gold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _Recap(
            juzCount: _selected.length,
            verses: verses,
            days: _days,
            startIso: today,
            endIso: end,
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              key: const ValueKey('goal-start'),
              onPressed: canStart ? _submit : null,
              icon: const Icon(Icons.flag_rounded, size: 18),
              label: const Text(
                'Commencer l\'objectif',
                style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 14,
                    fontWeight: FontWeight.w800),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _gold,
                foregroundColor: _night,
                disabledBackgroundColor: _border,
                disabledForegroundColor: _muted,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
            ),
          ),
          _History(goals: widget.history),
        ],
      ),
    );
  }
}

class _JuzGrid extends StatelessWidget {
  final Set<int> selected;
  final void Function(int juz) onToggle;

  const _JuzGrid({required this.selected, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 6,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      children: [
        for (var n = 1; n <= 30; n++)
          InkWell(
            key: ValueKey('juz-$n'),
            borderRadius: BorderRadius.circular(10),
            onTap: () => onToggle(n),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected.contains(n) ? _gold : _card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: selected.contains(n) ? _gold : _border),
              ),
              child: Text(
                '$n',
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: selected.contains(n) ? _night : _text,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Recap extends StatelessWidget {
  final int juzCount;
  final int verses;
  final int days;
  final String startIso;
  final String endIso;

  const _Recap({
    required this.juzCount,
    required this.verses,
    required this.days,
    required this.startIso,
    required this.endIso,
  });

  @override
  Widget build(BuildContext context) {
    final empty = juzCount == 0;
    final pages = GoalFormat.pagesLabel(GoalFormat.pagesPerDay(juzCount, days));
    final versesPerDay = verses == 0 ? 0 : (verses / days).round();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: empty
          ? const Text(
              'Sélectionne au moins un juz.',
              style: TextStyle(fontFamily: 'Nunito', fontSize: 13, color: _muted),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$juzCount juz · ${GoalFormat.number(verses)} versets',
                  style: const TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: _text),
                ),
                const SizedBox(height: 6),
                Text(
                  '≈ $pages pages (≈ $versesPerDay versets) par jour',
                  style: const TextStyle(
                      fontFamily: 'Nunito', fontSize: 13, color: _gold),
                ),
                const SizedBox(height: 2),
                Text(
                  GoalFormat.dateRangeLabel(startIso, endIso),
                  style: const TextStyle(
                      fontFamily: 'Nunito', fontSize: 12, color: _muted),
                ),
              ],
            ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Avec un objectif en cours
// ─────────────────────────────────────────────────────────────────────────

class _ActiveView extends StatelessWidget {
  final GoalState state;
  final List<Surah> surahs;
  final Future<void> Function() onAbandon;

  /// « Lire la suite » : prolonge l'extrait ; retourne false si rien de plus.
  final Future<bool> Function() onMore;

  const _ActiveView({
    required this.state,
    required this.surahs,
    required this.onAbandon,
    required this.onMore,
  });

  Future<void> _readMore(BuildContext context) async {
    final extended = await onMore();
    if (extended && context.mounted) context.go('/goal/read');
  }

  Future<void> _confirmAbandon(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: _border),
        ),
        title: const Text(
          'Abandonner l\'objectif ?',
          style: TextStyle(
              fontFamily: 'CormorantGaramond',
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: _text),
        ),
        content: const Text(
          'Il restera dans ton historique. Les versets déjà lus restent lus.',
          style: TextStyle(
              fontFamily: 'Nunito', fontSize: 13, color: _muted, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annuler',
                style: TextStyle(fontFamily: 'Nunito', color: _muted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Abandonner',
                style: TextStyle(
                    fontFamily: 'Nunito',
                    fontWeight: FontWeight.w700,
                    color: _orange)),
          ),
        ],
      ),
    );
    if (confirmed == true) await onAbandon();
  }

  @override
  Widget build(BuildContext context) {
    final goal = state.goal!;
    final progress = state.progress!;
    final names = {for (final s in surahs) s.surah: s.name};
    final paceColor = _paceColor(progress.pace);
    final percent = (progress.fraction * 100).floor();

    final extract = state.extract;
    final extractDone = state.isExtractDone;
    final extractRead =
        extract.verses.where((v) => state.readKeys.contains(v.key)).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Avancement global ──
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _gold.withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.flag_rounded, color: _gold, size: 18),
                    const SizedBox(width: 8),
                    const Text(
                      'Objectif en cours',
                      style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _gold),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  GoalFormat.juzLabel(goal.juz),
                  style: const TextStyle(
                      fontFamily: 'CormorantGaramond',
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: _text),
                ),
                Text(
                  GoalFormat.dateRangeLabel(goal.startDate, goal.endDate),
                  style: const TextStyle(
                      fontFamily: 'Nunito', fontSize: 12, color: _muted),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$percent %',
                      style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: paceColor),
                    ),
                    Text(
                      '${GoalFormat.number(progress.readVerses)} / '
                      '${GoalFormat.number(progress.totalVerses)} versets',
                      style: const TextStyle(
                          fontFamily: 'Nunito', fontSize: 12, color: _muted),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: progress.fraction,
                    minHeight: 6,
                    backgroundColor: _border,
                    valueColor: AlwaysStoppedAnimation(paceColor),
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _Chip('Jour ${progress.dayIndex} / ${progress.daysTotal}',
                        _muted),
                    _Chip(GoalFormat.daysLeftLabel(progress.daysLeft), _muted),
                    _Chip(GoalFormat.paceLabel(progress.pace), paceColor),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── Extrait du jour ──
          if (!extract.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: extractDone ? _green.withValues(alpha: 0.12) : _card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: extractDone
                      ? _green.withValues(alpha: 0.45)
                      : _gold.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        extractDone
                            ? Icons.check_circle_rounded
                            : Icons.menu_book_rounded,
                        color: extractDone ? _green : _gold,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        extractDone
                            ? 'Extrait du jour terminé'
                            : 'Extrait du jour',
                        style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: extractDone ? _green : _gold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    GoalFormat.extractLabel(extract, names),
                    style: TextStyle(
                        fontFamily: 'CormorantGaramond',
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: extractDone ? _green : _text),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    extractDone
                        ? '${extract.length} versets lus'
                        : '$extractRead / ${extract.length} versets lus',
                    style: const TextStyle(
                        fontFamily: 'Nunito', fontSize: 12, color: _muted),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      key: ValueKey(extractDone ? 'goal-more' : 'goal-read'),
                      onPressed: extractDone
                          ? () => _readMore(context)
                          : () => context.go('/goal/read'),
                      icon: Icon(
                        extractDone
                            ? Icons.add_rounded
                            : Icons.menu_book_rounded,
                        size: 18,
                      ),
                      label: Text(
                        extractDone
                            ? 'Lire la suite'
                            : (extractRead > 0
                                ? 'Reprendre l\'extrait'
                                : 'Lire l\'extrait'),
                        style: const TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 14,
                            fontWeight: FontWeight.w800),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: extractDone ? _green : _gold,
                        foregroundColor: _night,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _confirmAbandon(context),
              icon: const Icon(Icons.close_rounded, size: 16, color: _orange),
              label: const Text(
                'Abandonner cet objectif',
                style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _orange),
              ),
            ),
          ),
          _History(goals: state.history),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Éléments communs
// ─────────────────────────────────────────────────────────────────────────

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
            fontFamily: 'Nunito',
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: _muted),
      );
}

class _Chip extends StatelessWidget {
  final String label;
  final Color color;
  const _Chip(this.label, this.color);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color),
        ),
      );
}

class _CompletedBanner extends StatelessWidget {
  final Goal goal;
  const _CompletedBanner({required this.goal});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: _green.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _green.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: [
            const Icon(Icons.emoji_events_rounded, color: _green, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Objectif terminé, Alhamdulillah !',
                    style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: _green),
                  ),
                  Text(
                    GoalFormat.juzLabel(goal.juz),
                    style: const TextStyle(
                        fontFamily: 'Nunito', fontSize: 12, color: _muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _History extends StatelessWidget {
  final List<Goal> goals;
  const _History({required this.goals});

  @override
  Widget build(BuildContext context) {
    if (goals.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle('Historique'),
          const SizedBox(height: 10),
          for (final goal in goals.take(8)) _HistoryRow(goal: goal),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  final Goal goal;
  const _HistoryRow({required this.goal});

  @override
  Widget build(BuildContext context) {
    final (icon, color, result) = switch (goal.status) {
      GoalStatus.completed => (
          Icons.check_circle_rounded,
          _green,
          'Terminé${goal.closedDate == null ? '' : ' le ${GoalFormat.dateLabel(goal.closedDate!)}'}',
        ),
      GoalStatus.expired => (
          Icons.hourglass_bottom_rounded,
          _orange,
          'Non terminé (échéance le ${GoalFormat.dateLabel(goal.endDate)})',
        ),
      GoalStatus.abandoned => (
          Icons.remove_circle_outline_rounded,
          _muted,
          'Abandonné${goal.closedDate == null ? '' : ' le ${GoalFormat.dateLabel(goal.closedDate!)}'}',
        ),
      GoalStatus.active => (Icons.flag_rounded, _gold, 'En cours'),
    };
    final days = GoalPlanner.daysTotal(goal.startDate, goal.endDate);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${GoalFormat.juzLabel(goal.juz)} · ${GoalFormat.durationLabel(days)}',
                  style: const TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _text),
                ),
                const SizedBox(height: 2),
                Text(
                  result,
                  style: TextStyle(
                      fontFamily: 'Nunito', fontSize: 12, color: color),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
