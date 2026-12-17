// home_page.dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_journey/models/surah.dart';
import 'package:quran_journey/models/verse.dart';
import 'package:quran_journey/providers/challenge_provider.dart';
import 'package:quran_journey/providers/chars_progress_provider.dart';
import 'package:quran_journey/providers/daily_verse_provider.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:quran_journey/providers/quran_provider.dart';
import 'package:quran_journey/providers/suggestions_provider.dart';
import 'package:quran_journey/widgets/goal_home_card.dart';
import 'package:quran_journey/widgets/suggestion_card.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quranAsync = ref.watch(quranProvider);
    final progressAsync = ref.watch(progressProvider);
    final challenge = ref.watch(challengeProvider);
    final dailyVerseData = ref.watch(dailyVerseProvider);
    final lastRead = progressAsync.value?.lastReadPosition;

    final streak = progressAsync.value?.currentStreak ?? 0;
    final record = progressAsync.value?.recordStreak ?? 0;

    final canTap = challenge.hasValue && challenge.value!.todayCompleted < 5;

    return Scaffold(
      backgroundColor: const Color(0xFF0D1B2A),
      body: quranAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: Color(0xFFD4A84B)),
        ),
        error: (e, _) => Center(child: Text('Erreur: $e')),
        data: (surahs) {
          // Versets : pour les textes
          final total = surahs.fold(0, (p, s) => p + s.totalVerses);
          final read = surahs.fold(0, (p, s) => p + s.readCount);

          // Caractères : pour la jauge
          final chars = ref.watch(charsProgressProvider);
          final globalPct = chars.total > 0 ? chars.read / chars.total : 0.0;

          Surah? lastReadSurah;
          int? lastReadVerseNumber;
          if (lastRead != null) {
            try {
              lastReadSurah = surahs.firstWhere((s) => s.surah == lastRead.$1);
              lastReadVerseNumber = lastRead.$2;
            } catch (_) {
              lastReadSurah = null;
            }
          }

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: _Header(
                  streak: streak,
                  read: read,
                  total: total,
                  globalPct: globalPct,
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                  child: ElevatedButton.icon(
                    onPressed: () => context.push('/lecture/read'),
                    icon: const Icon(Icons.menu_book_rounded, size: 20),
                    label: Text(
                      'Commencer la lecture',
                      style: TextStyle(fontFamily: 'Nunito',
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD4A84B),
                      foregroundColor: const Color(0xFF0D1B2A),
                      minimumSize: const Size(double.infinity, 52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: GoalHomeCard()),
              if (lastReadSurah != null && lastReadVerseNumber != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
                    child: _BookmarkCard(
                      surah: lastReadSurah,
                      verseNumber: lastReadVerseNumber,
                      onTap: (surah, verse) {
                        context.push(
                          '/lecture/surah',
                          extra: {'surah': surah, 'scrollToVerse': verse},
                        );
                      },
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
                  child: _ChallengeCard(
                    challenge: challenge,
                    surahs: surahs,
                    onTap: canTap ? () => context.push('/challenges') : null,
                  ),
                ),
              ),
              if (record > 1)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
                    child: _StreakCard(streak: streak, record: record),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
                    child: const _SuggestionsSection(),
                  ),
                ),
              if (dailyVerseData != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
                    child: _DailyVerseCard(
                      verse: dailyVerseData.verse,
                      surahName: dailyVerseData.surah.name,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final int streak, read, total;
  final double globalPct;
  const _Header({
    required this.streak,
    required this.read,
    required this.total,
    required this.globalPct,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A2E42), Color(0xFF0D1B2A)],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Image.asset(
                    'assets/images/logo_bis.png',
                    height: 40,
                    width: 40,
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'QuranJourney',
                        style: TextStyle(fontFamily: 'CormorantGaramond',
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFD4A84B),
                        ),
                      ),
                      Text(
                        'Votre compagnon de lecture',
                        style: TextStyle(fontFamily: 'Nunito',
                          fontSize: 12,
                          color: const Color(0xFF8A9BAD),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  if (streak > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD4A84B).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFFD4A84B).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.local_fire_department_rounded,
                            color: Color(0xFFD4A84B),
                            size: 16,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$streak',
                            style: TextStyle(fontFamily: 'Nunito',
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFFD4A84B),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                'بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيم',
                style: TextStyle(fontFamily: 'Amiri',
                  fontSize: 22,
                  color: const Color(0xFFD4A84B),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                "Au nom d’Allah, le Clément, le Miséricordieux",
                style: TextStyle(fontFamily: 'Nunito',
                  fontSize: 13,
                  color: const Color(0xFF8A9BAD),
                  fontStyle: FontStyle.italic,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Progression globale',
                    style: TextStyle(fontFamily: 'Nunito',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF8A9BAD),
                    ),
                  ),
                  Text(
                    '$read / $total versets',
                    style: TextStyle(fontFamily: 'Nunito',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFD4A84B),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: globalPct),
                  duration: const Duration(milliseconds: 1200),
                  curve: Curves.easeOutCubic,
                  builder: (_, val, _) => LinearProgressIndicator(
                    value: val,
                    minHeight: 6,
                    backgroundColor: const Color(0xFF243D56),
                    valueColor: const AlwaysStoppedAnimation(Color(0xFFD4A84B)),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${(globalPct * 100).toStringAsFixed(1)}% du Coran lu',
                style: TextStyle(fontFamily: 'Nunito',
                  fontSize: 12,
                  color: const Color(0xFF8A9BAD),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Modifié pour accepter surah et verseNumber directement
class _BookmarkCard extends StatelessWidget {
  final Surah surah;
  final int verseNumber;
  final void Function(Surah, int) onTap;
  const _BookmarkCard({
    required this.surah,
    required this.verseNumber,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onTap(surah, verseNumber),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF1A2E42),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: const Color(0xFFD4A84B).withValues(alpha: 0.2),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFFD4A84B).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFFD4A84B).withValues(alpha: 0.3),
                ),
              ),
              child: const Icon(
                Icons.bookmark_rounded,
                color: Color(0xFFD4A84B),
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Reprendre la lecture',
                    style: TextStyle(fontFamily: 'Nunito',
                      fontSize: 11,
                      color: const Color(0xFF8A9BAD),
                    ),
                  ),
                  Text(
                    '${surah.name} — Verset $verseNumber',
                    style: TextStyle(fontFamily: 'Nunito',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFE8DCC8),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFF8A9BAD),
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  final AsyncValue<ChallengeState> challenge;
  final List<Surah> surahs;
  final VoidCallback? onTap;  // ← nullable

  const _ChallengeCard({
    required this.challenge,
    required this.surahs,
    this.onTap,  // ← nullable
  });

  @override
  Widget build(BuildContext context) {
    return challenge.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (state) {
        final isCompleted = state.isCompleted || state.todayCompleted >= 5;
        final active = state.activeChallenge;
        return GestureDetector(
          onTap: onTap,  // ← si null, aucun tap
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isCompleted
                  ? const Color(0xFF2D7D6F).withValues(alpha: 0.10)
                  : const Color(0xFF1A2E42),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isCompleted
                    ? const Color(0xFF3A9E8E).withValues(alpha: 0.35)
                    : const Color(0xFFD4A84B).withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  isCompleted
                      ? Icons.emoji_events_rounded
                      : Icons.local_fire_department_rounded,
                  color: isCompleted
                      ? const Color(0xFF3A9E8E)
                      : const Color(0xFFD4A84B),
                  size: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isCompleted
                            ? 'Challenge relevé !'
                            : active != null
                            ? 'Challenge : ${active.displayTitle}'
                            : state.todayCompleted >= 5
                            ? '5 challenges accomplis'
                            : 'Lancer un challenge',
                        style: TextStyle(fontFamily: 'Nunito',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: isCompleted
                              ? const Color(0xFF3A9E8E)
                              : const Color(0xFFE8DCC8),
                        ),
                      ),
                      Text(
                        isCompleted
                            ? 'MashAllah — ${state.todayCount}/5 aujourd\'hui'
                            : active != null
                            ? '${active.displayVerses} · ${state.todayCompleted}/5'
                            : 'Calibré sur votre lecture',
                        style: TextStyle(fontFamily: 'Nunito',
                          fontSize: 11,
                          color: const Color(0xFF8A9BAD),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF8A9BAD),
                  size: 18,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StreakCard extends StatelessWidget {
  final int streak, record;
  const _StreakCard({required this.streak, required this.record});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A2E42),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF243D56)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.local_fire_department_rounded,
            color: Color(0xFFD4A84B),
            size: 22,
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Streak actuel',
                style: TextStyle(fontFamily: 'Nunito',
                  fontSize: 11,
                  color: const Color(0xFF8A9BAD),
                ),
              ),
              Text(
                '$streak jour${streak > 1 ? "s" : ""} consécutif${streak > 1 ? "s" : ""}',
                style: TextStyle(fontFamily: 'Nunito',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFD4A84B),
                ),
              ),
            ],
          ),
          const Spacer(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Record',
                style: TextStyle(fontFamily: 'Nunito',
                  fontSize: 11,
                  color: const Color(0xFF8A9BAD),
                ),
              ),
              Text(
                '$record jour${record > 1 ? "s" : ""}',
                style: TextStyle(fontFamily: 'Nunito',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF3A9E8E),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SuggestionsSection extends ConsumerWidget {
  const _SuggestionsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suggestionsAsync = ref.watch(suggestionsProvider);
    return suggestionsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (items) {
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Suggestion de lecture',
                  style: TextStyle(fontFamily: 'Nunito',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF8A9BAD),
                  ),
                ),
                if (items.length > 1) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD4A84B).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${items.length}',
                      style: TextStyle(fontFamily: 'Nunito',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFD4A84B),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            if (items.length == 1)
              SuggestionCard(
                suggestion: items.first.suggestion,
                isRead: items.first.isReadToday,
                onRead: () => _onRead(context, ref, items.first.suggestion.surahNumber),
              )
            else
              SizedBox(
                height: 280,
                child: PageView.builder(
                  itemCount: items.length,
                  controller: PageController(viewportFraction: 0.92),
                  itemBuilder: (_, i) => Padding(
                    padding: EdgeInsets.only(
                      right: i < items.length - 1 ? 10 : 0,
                    ),
                    child: SuggestionCard(
                      suggestion: items[i].suggestion,
                      isRead: items[i].isReadToday,
                      onRead: () => _onRead(context, ref, items[i].suggestion.surahNumber),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  void _onRead(BuildContext context, WidgetRef ref, int surahNumber) {
    final surahs = ref.read(quranProvider).value;
    if (surahs != null) {
      final surah = surahs.firstWhere((s) => s.surah == surahNumber);
      context.push('/lecture/surah', extra: {'surah': surah});
    }
  }
}

class _DailyVerseCard extends StatelessWidget {
  final Verse verse;
  final String surahName;
  const _DailyVerseCard({required this.verse, required this.surahName});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFF1A2E42),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFD4A84B).withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFD4A84B).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFFD4A84B).withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.auto_awesome,
                  color: Color(0xFFD4A84B),
                  size: 13,
                ),
                const SizedBox(width: 5),
                Text(
                  'Verset du jour',
                  style: TextStyle(fontFamily: 'Nunito',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFD4A84B),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            verse.text,
            textAlign: TextAlign.justify,
            textDirection: TextDirection.rtl,
            style: TextStyle(fontFamily: 'Amiri',
              fontSize: 20,
              height: 1.9,
              color: const Color(0xFFE8DCC8),
            ),
          ),
          const SizedBox(height: 14),
          const Divider(color: Color(0xFF243D56), height: 1),
          const SizedBox(height: 10),
          Text(
            'Sourate $surahName — Verset ${verse.verse}',
            style: TextStyle(fontFamily: 'Nunito',
              fontSize: 12,
              fontStyle: FontStyle.italic,
              color: const Color(0xFF8A9BAD),
            ),
          ),
        ],
      ),
    );
  }
}
