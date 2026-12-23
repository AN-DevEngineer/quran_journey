import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:quran_journey/database/repositories/app_state_repository.dart';
import 'package:quran_journey/database/repositories/challenge_repository.dart';
import 'package:quran_journey/database/repositories/challenge_block_repository.dart';
import 'package:quran_journey/database/repositories/challenge_verse_read_repository.dart';
import 'package:quran_journey/database/repositories/reading_log_repository.dart';
import 'package:quran_journey/utils/challenge_catalog.dart';
import 'package:quran_journey/utils/challenge_planner.dart';
import 'package:quran_journey/utils/reading_average.dart';

class ActiveChallenge {
  final int? blockId; // id dans challenge_blocks
  final int surahNumber;
  final String surahName;
  final int totalVerses;
  final int? partStart;
  final int? partEnd;

  const ActiveChallenge({
    this.blockId,
    required this.surahNumber,
    required this.surahName,
    required this.totalVerses,
    this.partStart,
    this.partEnd,
  });

  bool get hasPart => partStart != null && partEnd != null;
  String get displayTitle => hasPart ? '$surahName — Versets $partStart à $partEnd' : surahName;
  String get displayVerses => hasPart
      ? '${partEnd! - partStart! + 1} versets'
      : '$totalVerses versets';
}

class ChallengeService {
  static final ChallengeService _instance = ChallengeService._internal();
  factory ChallengeService() => _instance;
  ChallengeService._internal();

  final _state = AppStateRepository();
  final _challengeRepo = ChallengeRepository();
  final _blockRepo = ChallengeBlockRepository();
  final _verseReadRepo = ChallengeVerseReadRepository();

  // Liste triée des sourates (par longueur réelle)
  List<int> _surahOrder = [];
  bool _orderLoaded = false;

  Future<void> _loadSurahOrder() async {
    if (_orderLoaded) return;
    try {
      final jsonString = await rootBundle.loadString('assets/data/surah_order.json');
      final List<dynamic> data = json.decode(jsonString);
      _surahOrder = data.map((e) => e as int).toList();
      _orderLoaded = true;
    } catch (e) {
      _surahOrder = List.generate(114, (i) => i + 1);
      _orderLoaded = true;
    }
  }

  Future<void> init() async {
    await _loadSurahOrder();
  }

  String _today() => clock().toIso8601String().substring(0, 10);

  // ─── Gestion du bloc actif ──────────────────────────────────────

  /// Retourne l'id du bloc actif (stocké dans app_state sous 'ch_active').
  Future<int?> get activeBlockId async {
    final v = await _state.getInt('ch_active');
    return v == 0 ? null : v;
  }

  /// L'horloge du service. Les tests la remplacent pour simuler les jours.
  static DateTime Function() clock = DateTime.now;

  Future<void> _setActive(int? blockId) =>
      _state.setInt('ch_active', blockId ?? 0);

  Future<int> get todayCount async => _state.getInt('ch_count_${_today()}');

  Future<bool> get canDoMoreToday async => (await todayCount) < 5;

  Future<void> _incrementCount() async {
    final today = _today();
    final c = await _state.getInt('ch_count_$today');
    await _state.setInt('ch_count_$today', c + 1);
  }

  /// Nombre de sourates entièrement proposées dans le cycle en cours (sur 114).
  Future<int> proposedSurahCount(ChallengeCatalog catalog) async {
    final blocks = await _blockRepo.getProposedBlocks();
    final ranges = [
      for (final b in blocks) ChallengeRange(b.surah, b.startVerse, b.endVerse),
    ];
    var count = 0;
    for (final surah in catalog.surahs.values) {
      if (ChallengePlanner.firstUncovered(surah, ranges) > surah.verses) count++;
    }
    return count;
  }

  // ─── Calcul de la moyenne de lecture ────────────────────────────

  /// Moyenne de lecture en CARACTÈRES par jour, sur les 7 jours qui précèdent
  /// aujourd'hui (aujourd'hui exclu). [surahs] donne les caractères de chaque
  /// verset ; [now] permet de simuler la date dans les tests.
  ///
  Future<double> averageCharsLastWeek(Map<int, ChallengeSurah> surahs,
      {DateTime? now}) async {
    final today = (now ?? clock()).toIso8601String().substring(0, 10);
    final dates = ReadingAverage.windowDates(today);
    final reads = await ReadingLogRepository()
        .getReadVersesBetween(dates.first, dates.last);
    return ReadingAverage.charsPerDay(
        reads: reads, surahs: surahs, today: today);
  }

  // ─── Choix du prochain challenge (voir challenge_planner.dart) ────

  Future<List<ChallengeSurah>> _ordered(ChallengeCatalog catalog) async {
    await _loadSurahOrder();
    return catalog.ordered(_surahOrder);
  }

  /// Budget du jour en caractères : la moyenne de lecture des 7 jours
  /// précédents, bornée entre les 5 premières sourates et 15 000.
  Future<int> dailyBudget(ChallengeCatalog catalog) async {
    final ordered = await _ordered(catalog);
    final average = await averageCharsLastWeek(catalog.surahs);
    return ChallengePlanner.budgetFor(
      averageChars: average,
      minBudget: ChallengePlanner.minBudget(ordered),
    );
  }

  /// Ce que le planificateur propose maintenant : un challenge, ou la raison
  /// pour laquelle il n'y en a pas.
  Future<ChallengePlan> _plan(ChallengeCatalog catalog) async {
    final ordered = await _ordered(catalog);
    final blocks = await _blockRepo.getProposedBlocks();
    final today = _today();
    var usedToday = 0;
    for (final b in blocks) {
      if (b.proposedDate == today) {
        usedToday += catalog.charsOf(b.surah, b.startVerse, b.endVerse);
      }
    }
    return ChallengePlanner.next(
      ordered: ordered,
      proposed: [
        for (final b in blocks) ChallengeRange(b.surah, b.startVerse, b.endVerse),
      ],
      budget: await dailyBudget(catalog),
      usedToday: usedToday,
      countToday: await todayCount,
    );
  }

  /// Peut-on créer un challenge maintenant ? Oui tant que la limite de 5 et le
  /// budget du jour le permettent. La fin de cycle compte comme « oui » : la
  /// création remet alors le cycle à zéro.
  Future<bool> canCreateMore(ChallengeCatalog catalog) async {
    final plan = await _plan(catalog);
    return plan.challenge != null || plan.stop == ChallengeStop.cycleCompleted;
  }

  // ─── Création d'un challenge ────────────────────────────────────

  Future<ActiveChallenge?> createChallenge(
      {required ChallengeCatalog catalog}) async {
    await _loadSurahOrder();
    if (!await canDoMoreToday) return null;
    if (catalog.surahs.isEmpty) return null;

    final plan = await _plan(catalog);
    if (plan.stop == ChallengeStop.cycleCompleted) {
      // Toutes les sourates ont été proposées : nouveau cycle. Le prochain
      // appel proposera le premier challenge (comme auparavant).
      await _resetCycle();
      return null;
    }
    final next = plan.challenge;
    if (next == null) return null; // budget ou limite du jour atteints

    final n = next.surah;
    final start = next.startVerse;
    final end = next.endVerse;
    final totalVerses = catalog.versesOf(n);
    final name = catalog.nameOf(n);

    // Insérer le bloc dans challenge_blocks
    final blockId = await _blockRepo.insertBlock(n, start, end, _today());

    // Mettre à jour l'état actif (blockId dans app_state)
    await _setActive(blockId);
    await _incrementCount();
    await _challengeRepo.insertCreated(surah: n, partStart: start, partEnd: end);

    return ActiveChallenge(
      blockId: blockId,
      surahNumber: n,
      surahName: name,
      totalVerses: totalVerses,
      partStart: start,
      partEnd: end,
    );
  }

  // ─── Récupération du challenge actif ────────────────────────────

  Future<ActiveChallenge?> getActiveChallenge(ChallengeCatalog catalog) async {
    final blockId = await activeBlockId;
    if (blockId == null) return null;
    try {
      final block = await _blockRepo.getById(blockId);
      if (block == null || !catalog.surahs.containsKey(block.surah)) {
        await _setActive(null);
        return null;
      }
      final totalVerses = catalog.versesOf(block.surah);
      final name = catalog.nameOf(block.surah);

      return ActiveChallenge(
        blockId: blockId,
        surahNumber: block.surah,
        surahName: name,
        totalVerses: totalVerses,
        partStart: block.startVerse,
        partEnd: block.endVerse,
      );
    } catch (_) {
      await _setActive(null);
      return null;
    }
  }

  // ─── Marquage d'un bloc comme complété ──────────────────────────

  Future<void> markChallengeCompleted(int surahNumber,
      {int totalVerses = 0, int? durationSeconds}) async {
    final blockId = await activeBlockId;
    if (blockId == null) return;

    final block = await _blockRepo.getById(blockId);
    if (block == null) {
      await _setActive(null);
      return;
    }

    // Marquer le bloc comme complété dans challenge_blocks
    await _blockRepo.markCompleted(blockId, _today());

    // Historique
    await _challengeRepo.insertCompleted(
      surah: surahNumber,
      partStart: block.startVerse,
      partEnd: block.endVerse,
      durationSeconds: durationSeconds,
    );

    // Fermer le challenge actif
    await _setActive(null);
  }

  // ─── Vérifications ──────────────────────────────────────────────

  /// Vérifie si le bloc actif est complété (tous ses versets cochés en challenge).
  Future<bool> isBlockCompleted(int blockId, int start, int end) async {
    return await _blockRepo.isBlockCompleted(blockId, start: start, end: end);
  }

  Future<bool> get activeChallengeCompleted async {
    final blockId = await activeBlockId;
    if (blockId == null) return false;
    final block = await _blockRepo.getById(blockId);
    if (block == null) return false;
    return await _blockRepo.isBlockCompleted(
      blockId,
      start: block.startVerse,
      end: block.endVerse,
    );
  }

  Future<bool> isTodayChallengeCompleted() async {
    final blockId = await activeBlockId;
    if (blockId == null) return true;
    return await activeChallengeCompleted;
  }

  // ─── Versets cochés dans un bloc ────────────────────────────────

  Future<Set<String>> getReadVersesForBlock(int blockId) =>
      _verseReadRepo.getReadVersesForBlock(blockId);

  // ─── Autres méthodes ─────────────────────────────────────────────

  Future<void> closeActiveChallenge() => _setActive(null);

  /// Récupère le bloc actif s'il a été proposé un autre jour et n'est pas complété.
  Future<int?> getExpiredChallenge() async {
    final blockId = await activeBlockId;
    if (blockId == null) return null;
    final block = await _blockRepo.getById(blockId);
    if (block == null) return null;
    if (block.proposedDate != null && block.proposedDate != _today() && !block.completed) {
      return blockId;
    }
    return null;
  }

  /// Reprend un bloc expiré : met à jour sa date de proposition et réincrémente le compteur.
  Future<void> resumeExpiredChallenge(int blockId) async {
    // Mettre à jour la date pour que le bloc ne soit plus considéré comme expiré.
    await _blockRepo.updateProposedDate(blockId, _today());
    await _incrementCount();
    await _setActive(blockId);
  }

  /// Réinitialise le cycle complet : vide challenge_blocks et challenge_verse_reads.
  Future<void> _resetCycle() async {
    await _blockRepo.resetAll();
    await _verseReadRepo.resetAll();
  }

  Future<void> resetAll() async {
    await _resetCycle();
    await _setActive(null);
    await _challengeRepo.resetAll();
    for (int i = 0; i < 30; i++) {
      final day = clock().subtract(Duration(days: i));
      await _state.remove('ch_count_${day.toIso8601String().substring(0, 10)}');
    }
  }

  // ─── Statut pour la page d'ordre ────────────────────────────────

  Future<List<int>> getSurahOrder() async {
    await _loadSurahOrder();
    return List.from(_surahOrder);
  }

  /// Statut d'une sourate, en versets proposés et terminés.
  Future<Map<String, dynamic>> getSurahStatus(int surahNumber,
      {required ChallengeCatalog catalog}) async {
    final surah = catalog.surahs[surahNumber]!;
    final blocks = (await _blockRepo.getProposedBlocks())
        .where((b) => b.surah == surahNumber)
        .toList();
    final completed = blocks.where((b) => b.completed).toList();
    final covered = ChallengePlanner.coveredVerses(surah,
        [for (final b in blocks) ChallengeRange(b.surah, b.startVerse, b.endVerse)]);
    final done = ChallengePlanner.coveredVerses(surah, [
      for (final b in completed) ChallengeRange(b.surah, b.startVerse, b.endVerse),
    ]);

    return {
      'proposed': covered > 0,
      'done': surah.verses > 0 && done == surah.verses,
      'coveredVerses': covered,
      'completedVerses': done,
      'totalVerses': surah.verses,
      'proposedCount': blocks.length,
      'completedCount': completed.length,
    };
  }
}
