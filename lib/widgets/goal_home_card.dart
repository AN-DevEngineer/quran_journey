// goal_home_card.dart
//
// Carte de l'accueil pour l'objectif :
//  - objectif en cours : l'extrait du jour, l'avancement et le rythme ;
//  - sinon : une invitation à fixer un objectif.
// Un appui ouvre l'onglet Objectif.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_journey/providers/goal_provider.dart';
import 'package:quran_journey/providers/quran_provider.dart';
import 'package:quran_journey/utils/goal_format.dart';
import 'package:quran_journey/utils/goal_planner.dart';

const _card = Color(0xFF1A2E42);
const _border = Color(0xFF243D56);
const _gold = Color(0xFFD4A84B);
const _text = Color(0xFFE8DCC8);
const _muted = Color(0xFF8A9BAD);
const _green = Color(0xFF3A9E8E);
const _orange = Color(0xFFE0794F);

class GoalHomeCard extends ConsumerWidget {
  const GoalHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // `.value` : la dernière donnée connue reste affichée pendant un
    // rechargement (la carte ne clignote pas à chaque verset coché).
    final goalState = ref.watch(goalProvider).value;
    if (goalState == null) return const SizedBox.shrink();

    final Widget card;
    if (goalState.hasActiveGoal) {
      final surahs = ref.watch(quranProvider).value ?? const [];
      final names = {for (final s in surahs) s.surah: s.name};
      card = _ActiveGoalCard(state: goalState, names: names);
    } else {
      card = const _InviteCard();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        // Extrait à lire : on y va directement. Sinon : l'onglet Objectif.
        onTap: () => context.push(
          goalState.hasActiveGoal && !goalState.isExtractDone
              ? '/goal/read'
              : '/goal',
        ),
        child: card,
      ),
    );
  }
}

class _InviteCard extends StatelessWidget {
  const _InviteCard();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _border),
        ),
        child: const Row(
          children: [
            Icon(Icons.flag_outlined, color: _gold, size: 22),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Fixer un objectif',
                    style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: _text),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Choisis des juz et une durée, l\'app propose ta part du jour.',
                    style: TextStyle(
                        fontFamily: 'Nunito', fontSize: 12, color: _muted),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: _muted),
          ],
        ),
      );
}

class _ActiveGoalCard extends StatelessWidget {
  final GoalState state;
  final Map<int, String> names;

  const _ActiveGoalCard({required this.state, required this.names});

  @override
  Widget build(BuildContext context) {
    final progress = state.progress!;
    final done = state.isExtractDone;
    final color = switch (progress.pace) {
      GoalPace.done || GoalPace.ahead => _green,
      GoalPace.onTrack => _gold,
      GoalPace.behind => _orange,
    };

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: done ? _green.withValues(alpha: 0.12) : _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: done
              ? _green.withValues(alpha: 0.45)
              : _gold.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(done ? Icons.check_circle_rounded : Icons.flag_rounded,
                  color: done ? _green : _gold, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  done
                      ? 'Extrait du jour terminé'
                      : 'Objectif · ${GoalFormat.juzLabel(state.goal!.juz)}',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: done ? _green : _gold),
                ),
              ),
              Text(
                'Jour ${progress.dayIndex} / ${progress.daysTotal}',
                style: const TextStyle(
                    fontFamily: 'Nunito', fontSize: 12, color: _muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            GoalFormat.extractLabel(state.extract, names),
            style: TextStyle(
                fontFamily: 'CormorantGaramond',
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: done ? _green : _text),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: progress.fraction,
              minHeight: 5,
              backgroundColor: _border,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${(progress.fraction * 100).floor()} % · '
                '${GoalFormat.daysLeftLabel(progress.daysLeft)}',
                style: const TextStyle(
                    fontFamily: 'Nunito', fontSize: 12, color: _muted),
              ),
              Text(
                GoalFormat.paceLabel(progress.pace),
                style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: color),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
