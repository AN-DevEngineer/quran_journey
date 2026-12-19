import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_journey/database/repositories/reading_log_repository.dart';
import 'package:quran_journey/database/repositories/verse_repository.dart';
import 'package:quran_journey/database/repositories/aggregate_repository.dart';
import 'package:quran_journey/database/repositories/app_state_repository.dart';
import 'package:quran_journey/database/repositories/challenge_block_repository.dart';
import 'package:quran_journey/database/repositories/challenge_verse_read_repository.dart';
import 'package:quran_journey/database/repositories/goal_repository.dart';
import 'package:quran_journey/database/repositories/goal_verse_read_repository.dart';
import 'package:quran_journey/models/daily_aggregate.dart';

// ── State ─────────────────────────────────────────────────────────────────
class ProgressState {
  final int totalRead;
  final int currentStreak;
  final int recordStreak;
  final bool readToday;
  final (int, int)? lastReadPosition;
  final List<DailyAggregate> last7Days;

  const ProgressState({
    this.totalRead = 0,
    this.currentStreak = 0,
    this.recordStreak = 0,
    this.readToday = false,
    this.lastReadPosition,
    this.last7Days = const [],
  });

  ProgressState copyWith({
    int? totalRead,
    int? currentStreak,
    int? recordStreak,
    bool? readToday,
    (int, int)? lastReadPosition,
    bool clearLastRead = false,
    List<DailyAggregate>? last7Days,
  }) {
    return ProgressState(
      totalRead: totalRead ?? this.totalRead,
      currentStreak: currentStreak ?? this.currentStreak,
      recordStreak: recordStreak ?? this.recordStreak,
      readToday: readToday ?? this.readToday,
      lastReadPosition:
          clearLastRead ? null : (lastReadPosition ?? this.lastReadPosition),
      last7Days: last7Days ?? this.last7Days,
    );
  }
}

// ── Provider ──────────────────────────────────────────────────────────────
final progressProvider =
    AsyncNotifierProvider<ProgressNotifier, ProgressState>(ProgressNotifier.new);

class ProgressNotifier extends AsyncNotifier<ProgressState> {
  late final VerseRepository _verseRepo;
  late final AggregateRepository _aggRepo;
  late final AppStateRepository _stateRepo;
  late final ReadingLogRepository _readingLogRepo;
  late final ChallengeBlockRepository _blockRepo;
  late final ChallengeVerseReadRepository _verseReadRepo;
  final GoalVerseReadRepository _goalReadRepo = GoalVerseReadRepository();
  final GoalRepository _goalRepo = GoalRepository();

  @override
  Future<ProgressState> build() async {
    _verseRepo = VerseRepository();
    _aggRepo = AggregateRepository();
    _stateRepo = AppStateRepository();
    _readingLogRepo = ReadingLogRepository();
    _blockRepo = ChallengeBlockRepository();
    _verseReadRepo = ChallengeVerseReadRepository();
    return _load();
  }

  String _today() => DateTime.now().toIso8601String().substring(0, 10);

  /// Recharge l'état (streak, lecture du jour, 7 derniers jours) sans passer par
  /// un état de chargement : utilisé au changement de jour.
  Future<void> refresh() async {
    state = AsyncData(await _load());
  }

  Future<ProgressState> _load() async {
    // D'abord vérifier que le streak est toujours valide (un jour manqué le
    // remet à zéro), puis le lire : sinon l'ancienne valeur serait affichée
    // jusqu'à la lecture du premier verset.
    await checkStreakIntegrity();

    final totalRead = await _verseRepo.getTotalRead();
    final streak = await _stateRepo.getInt('streak');
    final record = await _stateRepo.getInt('streak_record');
    final today = _today();

    final readToday = await _readingLogRepo.getReadCountForDate(today) > 0;

    final surah = await _stateRepo.getInt('last_read_surah');
    final verse = await _stateRepo.getInt('last_read_verse');
    final (int, int)? lastPos = (surah > 0 && verse > 0) ? (surah, verse) : null;

    final last7Counts = await _readingLogRepo.getLast7DaysCounts();
    final last7Days = <DailyAggregate>[];
    final now = DateTime.now();
    for (int i = 0; i < 7; i++) {
      final date = now.subtract(Duration(days: 6 - i)).toIso8601String().substring(0, 10);
      last7Days.add(DailyAggregate(date: date, versesRead: last7Counts[i]));
    }

    return ProgressState(
      totalRead: totalRead,
      currentStreak: streak,
      recordStreak: record,
      readToday: readToday,
      lastReadPosition: lastPos,
      last7Days: last7Days,
    );
  }

  Future<Map<String, bool>> getAllProgressMap() => _verseRepo.getAllProgress();

  Future<int> getDayCount(String dayKey) async {
    final date = dayKey.replaceFirst('day_', '');
    return await _readingLogRepo.getReadCountForDate(date);
  }

  // ── Toggle verset (lecture libre) ─────────────────────────────────────
  Future<void> toggle(int surah, int verse, {String source = 'free'}) async {
    final current = await _verseRepo.isVerseRead(surah, verse);
    final newValue = !current;

    await _verseRepo.setVerseRead(surah, verse, newValue);
    await _verseRepo.insertEvent(
        surah: surah, verse: verse, read: newValue, source: source);

    final today = _today();
    if (newValue) {
      await _updateStreak(today);
      await _readingLogRepo.recordRead(today, surah, verse, source);
      await _stateRepo.setInt('last_read_surah', surah);
      await _stateRepo.setInt('last_read_verse', verse);
    }

    final versesCount = await _readingLogRepo.getReadCountForDate(today);
    await _stateRepo.setInt('day_$today', versesCount);
    await _stateRepo.setInt('verses_$today', versesCount);

    state = AsyncData(await _load());
  }

  // ── Toggle verset en mode challenge ───────────────────────────────────
  /// Coche/décoche un verset dans le cadre d'un challenge.
  /// - Met à jour verse_progress (pour les stats, comme un toggle normal).
  /// - Met à jour reading_log (pour les stats quotidiennes).
  /// - Met à jour challenge_verse_reads (mémoire propre du challenge).
  Future<bool> toggleInChallenge(int blockId, int surah, int verse) async {
    final current = await _verseRepo.isVerseRead(surah, verse);
    final newValue = !current;

    // 1. verse_progress + verse_events
    await _verseRepo.setVerseRead(surah, verse, newValue);
    await _verseRepo.insertEvent(
      surah: surah,
      verse: verse,
      read: newValue,
      source: 'challenge',
    );

    final today = _today();

    if (newValue) {
      // 2. Streak + reading_log
      await _updateStreak(today);
      await _readingLogRepo.recordRead(today, surah, verse, 'challenge');
      await _stateRepo.setInt('last_read_surah', surah);
      await _stateRepo.setInt('last_read_verse', verse);

      // 3. Mémoire du challenge : insérer
      await _verseReadRepo.insertRead(blockId, surah, verse);
    } else {
      // 3. Mémoire du challenge : supprimer
      await _verseReadRepo.deleteRead(blockId, surah, verse);
    }

    // 4. Compteurs pour WorkManager
    final versesCount = await _readingLogRepo.getReadCountForDate(today);
    await _stateRepo.setInt('day_$today', versesCount);
    await _stateRepo.setInt('verses_$today', versesCount);

    state = AsyncData(await _load());

    return newValue;
  }

  Future<void> _updateStreak(String today) async {
    final todayCount = await _readingLogRepo.getReadCountForDate(today);
    if (todayCount > 0) return;

    final yesterday = DateTime.now()
        .subtract(const Duration(days: 1))
        .toIso8601String()
        .substring(0, 10);
    final yesterdayCount = await _readingLogRepo.getReadCountForDate(yesterday);
    final current = await _stateRepo.getInt('streak');
    final newStreak = (yesterdayCount > 0) ? current + 1 : 1;

    await _stateRepo.setInt('streak', newStreak);
    await _stateRepo.set('last_read_day', today);

    final record = await _stateRepo.getInt('streak_record');
    if (newStreak > record) await _stateRepo.setInt('streak_record', newStreak);

    await _aggRepo.updateStreak(today, newStreak);
  }

  Future<void> checkStreakIntegrity() async {
    final lastDay = await _stateRepo.get('last_read_day') ?? '';
    if (lastDay.isEmpty) return;
    final today = _today();
    final yesterday = DateTime.now()
        .subtract(const Duration(days: 1))
        .toIso8601String()
        .substring(0, 10);
    if (lastDay != today && lastDay != yesterday) {
      await _stateRepo.setInt('streak', 0);
    }
  }

  // ── Sourate complétée / retirée ───────────────────────────────────────
  Future<void> logSurahCompleted(int surah) async {
    await _stateRepo.set(
      'surah_completed_timestamp_$surah',
      DateTime.now().millisecondsSinceEpoch.toString(),
    );
  }

  Future<void> clearSurahCompleted(int surah) async {
    await _stateRepo.remove('surah_completed_timestamp_$surah');
  }

  // ── Juz complété / retiré ─────────────────────────────────────────────
  Future<void> logJuzCompleted() async {
    final count = await _stateRepo.getInt('juz_completed_count');
    await _stateRepo.setInt('juz_completed_count', count + 1);
  }

  Future<void> unlogJuzCompleted() async {
    final count = await _stateRepo.getInt('juz_completed_count');
    if (count > 0) await _stateRepo.setInt('juz_completed_count', count - 1);
  }

  // ── Hizb complété / retiré ────────────────────────────────────────────
  Future<void> logHizbCompleted() async {
    final count = await _stateRepo.getInt('hizb_completed_count');
    await _stateRepo.setInt('hizb_completed_count', count + 1);
  }

  Future<void> unlogHizbCompleted() async {
    final count = await _stateRepo.getInt('hizb_completed_count');
    if (count > 0) await _stateRepo.setInt('hizb_completed_count', count - 1);
  }

  // ── Décocher en masse ─────────────────────────────────────────────────
  Future<void> unmarkVerses(int surah, List<int> verses) async {
    await _verseRepo.setVersesUnread(surah, verses);
    final today = _today();
    final versesCount = await _readingLogRepo.getReadCountForDate(today);
    await _stateRepo.setInt('day_$today', versesCount);
    await _stateRepo.setInt('verses_$today', versesCount);
    state = AsyncData(await _load());
  }

  // ── Cocher plusieurs versets en une fois ──────────────────────────────
  Future<void> markVersesAsRead(int surah, List<int> verses) async {
    if (verses.isEmpty) return;
    final today = _today();
    for (final verse in verses) {
      await _verseRepo.setVerseRead(surah, verse, true);
      await _verseRepo.insertEvent(
        surah: surah,
        verse: verse,
        read: true,
        source: 'batch',
      );
      await _readingLogRepo.recordRead(today, surah, verse, 'batch');
    }
    await _updateStreak(today);
    await _stateRepo.setInt('last_read_surah', surah);
    if (verses.isNotEmpty) {
      await _stateRepo.setInt('last_read_verse', verses.last);
    }
    final versesCount = await _readingLogRepo.getReadCountForDate(today);
    await _stateRepo.setInt('day_$today', versesCount);
    await _stateRepo.setInt('verses_$today', versesCount);
    state = AsyncData(await _load());
  }

  // ── Cocher plusieurs versets en une fois (mode challenge) ────────────
  Future<void> markVersesAsReadInChallenge(int blockId, int surah, List<int> verses) async {
    if (verses.isEmpty) return;
    final today = _today();
    for (final verse in verses) {
      await _verseRepo.setVerseRead(surah, verse, true);
      await _verseRepo.insertEvent(
        surah: surah,
        verse: verse,
        read: true,
        source: 'challenge',
      );
      await _readingLogRepo.recordRead(today, surah, verse, 'challenge');
      await _verseReadRepo.insertRead(blockId, surah, verse);
    }
    await _updateStreak(today);
    await _stateRepo.setInt('last_read_surah', surah);
    if (verses.isNotEmpty) {
      await _stateRepo.setInt('last_read_verse', verses.last);
    }
    final versesCount = await _readingLogRepo.getReadCountForDate(today);
    await _stateRepo.setInt('day_$today', versesCount);
    await _stateRepo.setInt('verses_$today', versesCount);
    state = AsyncData(await _load());
  }

  // ── Toggle verset en mode objectif ────────────────────────────────────
  /// Coche/décoche un verset dans le cadre de l'extrait d'un objectif.
  /// Même mécanique que toggleInChallenge :
  /// - met à jour verse_progress (stats, comme un toggle normal) ;
  /// - met à jour reading_log (un verset compte une fois par jour, quel que
  ///   soit le chemin : lecture libre, challenge, suggestion ou objectif) ;
  /// - met à jour goal_verse_reads (mémoire propre de l'objectif).
  /// Décocher retire le verset de la mémoire de l'objectif mais, comme
  /// partout dans l'app, jamais du journal de lecture.
  Future<bool> toggleInGoal(int goalId, int surah, int verse) async {
    final current = await _verseRepo.isVerseRead(surah, verse);
    final newValue = !current;

    // 1. verse_progress + verse_events
    await _verseRepo.setVerseRead(surah, verse, newValue);
    await _verseRepo.insertEvent(
      surah: surah,
      verse: verse,
      read: newValue,
      source: 'goal',
    );

    final today = _today();

    if (newValue) {
      // 2. Streak + reading_log + dernière position
      await _updateStreak(today);
      await _readingLogRepo.recordRead(today, surah, verse, 'goal');
      await _stateRepo.setInt('last_read_surah', surah);
      await _stateRepo.setInt('last_read_verse', verse);

      // 3. Mémoire de l'objectif : insérer
      await _goalReadRepo.insertRead(goalId, surah, verse, today);
    } else {
      // 3. Mémoire de l'objectif : supprimer
      await _goalReadRepo.deleteRead(goalId, surah, verse);
    }

    // 4. Compteurs pour WorkManager
    final versesCount = await _readingLogRepo.getReadCountForDate(today);
    await _stateRepo.setInt('day_$today', versesCount);
    await _stateRepo.setInt('verses_$today', versesCount);

    state = AsyncData(await _load());

    return newValue;
  }

  // ── Cocher plusieurs versets en une fois (mode objectif) ──────────────
  Future<void> markVersesAsReadInGoal(
      int goalId, int surah, List<int> verses) async {
    if (verses.isEmpty) return;
    final today = _today();
    for (final verse in verses) {
      await _verseRepo.setVerseRead(surah, verse, true);
      await _verseRepo.insertEvent(
        surah: surah,
        verse: verse,
        read: true,
        source: 'goal',
      );
      await _readingLogRepo.recordRead(today, surah, verse, 'goal');
      await _goalReadRepo.insertRead(goalId, surah, verse, today);
    }
    await _updateStreak(today);
    await _stateRepo.setInt('last_read_surah', surah);
    await _stateRepo.setInt('last_read_verse', verses.last);
    final versesCount = await _readingLogRepo.getReadCountForDate(today);
    await _stateRepo.setInt('day_$today', versesCount);
    await _stateRepo.setInt('verses_$today', versesCount);
    state = AsyncData(await _load());
  }

  // ── Reset complet ─────────────────────────────────────────────────────
  Future<void> resetAll() async {
    await _verseRepo.resetAllProgress();
    await _aggRepo.resetAll();
    await _stateRepo.resetAll();
    await _readingLogRepo.resetAll();
    // Reset du domaine challenge
    await _blockRepo.resetAll();
    await _verseReadRepo.resetAll();
    // Reset du domaine objectifs
    await _goalRepo.resetAll();
    state = AsyncData(await _load());
  }

  // ── Moyenne semaine (pour ChallengeService) ───────────────────────────
  Future<int> getAverageLastWeek() async {
    final counts = await _readingLogRepo.getLast7DaysCounts();
    final total = counts.skip(1).take(6).fold(0, (s, c) => s + c);
    return (total / 6).round();
  }
  
}