import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_journey/providers/challenge_provider.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:quran_journey/providers/quran_provider.dart';

class ChallengePage extends ConsumerWidget {
  const ChallengePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final challengeAsync = ref.watch(challengeProvider);
    final quranAsync     = ref.watch(quranProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF0D1B2A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A2E42),
        title: Text('Challenges',
          style: TextStyle(fontFamily: 'CormorantGaramond',
            fontSize: 22, fontWeight: FontWeight.w700,
            color: const Color(0xFFD4A84B))),
        automaticallyImplyLeading: false,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: () => context.push('/challenges/order'),
            icon: const Icon(Icons.list_alt_rounded, color: Color(0xFFD4A84B)),
            tooltip: 'Voir l\'ordre des sourates',
          ),
        ],
      ),
      body: challengeAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: Color(0xFFD4A84B))),
        error: (e, _) => Center(child: Text('Erreur: $e')),
        data: (state) {
          final surahs = quranAsync.value ?? [];
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CycleCard(state: state),
                const SizedBox(height: 20),
                if (state.activeChallenge != null && surahs.isNotEmpty)
                  _ActiveCard(
                    state: state,
                    onStart: () async {
                      final ch = state.activeChallenge!;
                      final surah = surahs.firstWhere((s) => s.surah == ch.surahNumber);
                      final completed = await context.push<bool>(
                        '/lecture/surah',
                        extra: {
                          'surah': surah,
                          'fromChallenge': true,
                          'challengeStart': ch.partStart,
                          'challengeEnd': ch.partEnd,
                        },
                      ) ?? false;

                      if (completed && context.mounted) {
                        // Recharger l'état pour avoir le compteur du jour à jour
                        ref.invalidate(challengeProvider);
                        await Future.delayed(const Duration(milliseconds: 100));
                        final updated = ref.read(challengeProvider).value;
                        if (updated != null && context.mounted) {
                          await _showCompletionDialog(context, ref, updated);
                        }
                      }
                    },
                  )
                else if (state.todayCompleted >= 5 || !state.canCreate)
                  _MaxCard(completed: state.todayCompleted)
                else
                  _NewCard(
                    onCreate: () async {
                      await ref.read(challengeProvider.notifier).createChallenge();
                    },
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _showCompletionDialog(
      BuildContext context, WidgetRef ref, ChallengeState state) async {
    await ref.read(challengeProvider.notifier).closeActive();
    if (!context.mounted) return;

    // Limite de 5 par jour et budget du jour.
    final canMore = ref.read(challengeProvider).value?.canCreate ?? false;

    final wantMore = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: const Color(0xFF1A2E42),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: const Color(0xFFD4A84B).withValues(alpha: 0.4), width: 1.5)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('بَارَكَ اللَّهُ فِيكَ',
              style: TextStyle(fontFamily: 'Amiri',
                fontSize: 26, color: const Color(0xFFD4A84B), height: 1.6)),
            const SizedBox(height: 16),
            Text('Challenge relevé !',
              style: TextStyle(fontFamily: 'CormorantGaramond',
                fontSize: 22, fontWeight: FontWeight.w700,
                color: const Color(0xFFE8DCC8))),
            const SizedBox(height: 8),
            Text(
              canMore
                  ? 'Partant pour le prochain challenge ?'
                  : 'Les challenges du jour sont terminés. À demain !',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Nunito',
                fontSize: 13, color: const Color(0xFF8A9BAD), height: 1.5)),
            const SizedBox(height: 24),
            if (canMore)
              Row(children: [
                Expanded(child: OutlinedButton(
                  onPressed: () {
                    if (dialogContext.mounted) Navigator.pop(dialogContext, false);
                  },
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF243D56)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12))),
                  child: Text('Non merci', style: TextStyle(fontFamily: 'Nunito',
                    color: const Color(0xFF8A9BAD),
                    fontWeight: FontWeight.w600)),
                )),
                const SizedBox(width: 12),
                Expanded(child: ElevatedButton(
                  onPressed: () {
                    if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD4A84B),
                    foregroundColor: const Color(0xFF0D1B2A),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                    elevation: 0),
                  child: Text('Oui !', style: TextStyle(fontFamily: 'Nunito',
                    fontWeight: FontWeight.w800)),
                )),
              ])
            else
              SizedBox(width: double.infinity, child: ElevatedButton(
                onPressed: () {
                  if (dialogContext.mounted) Navigator.pop(dialogContext, false);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD4A84B),
                  foregroundColor: const Color(0xFF0D1B2A),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                  elevation: 0),
                child: Text('Alhamdulillah', style: TextStyle(fontFamily: 'Nunito',
                  fontWeight: FontWeight.w800)),
              )),
          ]),
        ),
      ),
    );

    if (wantMore == true && context.mounted) {
      await ref.read(challengeProvider.notifier).createChallenge();
    }
  }
}

// ── Widgets ───────────────────────────────────────────────────────────────

class _CycleCard extends StatelessWidget {
  final ChallengeState state;
  const _CycleCard({required this.state});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1A2E42),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF243D56))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Sourates proposées',
            style: TextStyle(fontFamily: 'Nunito',fontSize: 13,
              fontWeight: FontWeight.w600, color: const Color(0xFF8A9BAD))),
          Text('${state.proposedCount} / 114',
            style: TextStyle(fontFamily: 'Nunito',fontSize: 13,
              fontWeight: FontWeight.w700, color: const Color(0xFFD4A84B))),
        ]),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: state.proposedCount / 114, minHeight: 5,
            backgroundColor: const Color(0xFF243D56),
            valueColor: const AlwaysStoppedAnimation(Color(0xFFD4A84B)))),
        const SizedBox(height: 8),
        Text('Ordre par longueur réelle (du plus court au plus long)',
          style: TextStyle(fontFamily: 'Nunito',
            fontSize: 11, color: const Color(0xFFD4A84B))),
        const SizedBox(height: 2),
        Text(
          // La journée peut finir avant 5 challenges (budget de lecture).
          !state.canCreate &&
                  state.activeChallenge == null &&
                  state.todayCompleted < 5
              ? "Aujourd'hui : ${state.todayCompleted} (journée terminée)"
              : "Aujourd'hui : ${state.todayCompleted} / 5",
          style: TextStyle(fontFamily: 'Nunito',
            fontSize: 11, color: const Color(0xFF8A9BAD))),
      ]),
    );
  }
}

class _ActiveCard extends StatelessWidget {
  final ChallengeState state;
  final VoidCallback onStart;
  const _ActiveCard({required this.state, required this.onStart});

  @override
  Widget build(BuildContext context) {
    final ch = state.activeChallenge!;
    final isCompleted = state.isCompleted;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: isCompleted
            ? const Color(0xFF2D7D6F).withValues(alpha: 0.12)
            : const Color(0xFF1A2E42),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isCompleted
              ? const Color(0xFF3A9E8E).withValues(alpha: 0.45)
              : const Color(0xFFD4A84B).withValues(alpha: 0.3))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(
            isCompleted
                ? Icons.emoji_events_rounded
                : Icons.local_fire_department_rounded,
            color: isCompleted
                ? const Color(0xFF3A9E8E) : const Color(0xFFD4A84B),
            size: 20),
          const SizedBox(width: 8),
          Text(isCompleted ? 'Challenge relevé !' : 'Challenge du jour',
            style: TextStyle(fontFamily: 'Nunito',fontSize: 12, fontWeight: FontWeight.w700,
              color: isCompleted
                  ? const Color(0xFF3A9E8E) : const Color(0xFFD4A84B))),
        ]),
        const SizedBox(height: 16),
        Text(ch.displayTitle,
          style: TextStyle(fontFamily: 'CormorantGaramond',fontSize: 26,
            fontWeight: FontWeight.w700,
            color: isCompleted
                ? const Color(0xFF3A9E8E) : const Color(0xFFE8DCC8))),
        Text(ch.displayVerses,
          style: TextStyle(fontFamily: 'Nunito',
            fontSize: 13, color: const Color(0xFF8A9BAD))),
        if (!isCompleted) ...[
          const SizedBox(height: 16),
          SizedBox(width: double.infinity, child: ElevatedButton.icon(
            onPressed: onStart,
            icon: const Icon(Icons.menu_book_rounded, size: 16),
            label: Text('Commencer le challenge',
              style: TextStyle(fontFamily: 'Nunito',
                fontSize: 14, fontWeight: FontWeight.w700)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD4A84B),
              foregroundColor: const Color(0xFF0D1B2A),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
              elevation: 0),
          )),
        ] else ...[
          const SizedBox(height: 12),
          Row(children: [
            const Icon(Icons.auto_awesome_rounded,
              color: Color(0xFF3A9E8E), size: 16),
            const SizedBox(width: 6),
            Text('MashAllah, challenge complété !',
              style: TextStyle(fontFamily: 'Nunito',fontSize: 12,
                fontWeight: FontWeight.w600, color: const Color(0xFF3A9E8E))),
          ]),
        ],
      ]),
    );
  }
}

class _NewCard extends ConsumerWidget {
  final VoidCallback onCreate;
  const _NewCard({required this.onCreate});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // La taille des challenges suit la lecture des jours précédents
    // (aujourd'hui exclu).
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final hasRecentReading = ref.watch(progressProvider).value?.last7Days
            .any((d) => d.date != today && d.versesRead > 0) ??
        false;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFF1A2E42),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFD4A84B).withValues(alpha: 0.2))),
      child: Column(children: [
        const Icon(Icons.local_fire_department_rounded,
          color: Color(0xFFD4A84B), size: 40),
        const SizedBox(height: 14),
        Text('Prêt pour un challenge ?',
          style: TextStyle(fontFamily: 'CormorantGaramond',fontSize: 22,
            fontWeight: FontWeight.w700, color: const Color(0xFFE8DCC8))),
        const SizedBox(height: 6),
        Text(
          hasRecentReading
              ? 'Calibré sur votre lecture des 7 derniers jours.'
              : 'On commence par les sourates courtes.',
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: 'Nunito',fontSize: 13,
            color: const Color(0xFF8A9BAD), height: 1.5)),
        const SizedBox(height: 20),
        SizedBox(width: double.infinity, child: ElevatedButton.icon(
          onPressed: onCreate,
          icon: const Icon(Icons.bolt_rounded, size: 18),
          label: Text('Lancer un challenge',
            style: TextStyle(fontFamily: 'Nunito',fontSize: 15, fontWeight: FontWeight.w800)),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFD4A84B),
            foregroundColor: const Color(0xFF0D1B2A),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
            elevation: 0),
        )),
      ]),
    );
  }
}

class _MaxCard extends StatelessWidget {
  /// Challenges terminés aujourd'hui (5 = limite ; moins = budget du jour atteint).
  final int completed;
  const _MaxCard({required this.completed});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFF1A2E42),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF3A9E8E).withValues(alpha: 0.3))),
      child: Column(children: [
        const Icon(Icons.emoji_events_rounded,
          color: Color(0xFF3A9E8E), size: 40),
        const SizedBox(height: 14),
        Text(completed >= 5
            ? '5 challenges accomplis !'
            : 'Les challenges du jour sont terminés',
          style: TextStyle(fontFamily: 'CormorantGaramond',fontSize: 22,
            fontWeight: FontWeight.w700, color: const Color(0xFFE8DCC8))),
        const SizedBox(height: 6),
        Text('MashAllah. Revenez demain pour de nouveaux challenges.',
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: 'Nunito',fontSize: 13,
            color: const Color(0xFF8A9BAD), height: 1.5)),
      ]),
    );
  }
}