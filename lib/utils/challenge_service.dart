import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:quran_journey/database/repositories/app_state_repository.dart';
import 'package:quran_journey/database/repositories/challenge_repository.dart';
import 'package:quran_journey/database/repositories/challenge_block_repository.dart';
import 'package:quran_journey/database/repositories/challenge_verse_read_repository.dart';
import 'package:quran_journey/database/repositories/reading_log_repository.dart';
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

  String _today() => DateTime.now().toIso8601String().substring(0, 10);

  // ─── Gestion du bloc actif ──────────────────────────────────────

  /// Retourne l'id du bloc actif (stocké dans app_state sous 'ch_active').
  Future<int?> get activeBlockId async {
    final v = await _state.getInt('ch_active');
    return v == 0 ? null : v;
  }

  Future<void> _setActive(int? blockId) =>
      _state.setInt('ch_active', blockId ?? 0);

  Future<int> get todayCount async => _state.getInt('ch_count_${_today()}');

  Future<bool> get canDoMoreToday async => (await todayCount) < 5;

  Future<void> _incrementCount() async {
    final today = _today();
    final c = await _state.getInt('ch_count_$today');
    await _state.setInt('ch_count_$today', c + 1);
  }

  /// Compteur de blocs déjà proposés (au moins une fois).
  Future<int> get proposedCount async {
    final proposed = await _blockRepo.getProposedBlocksSet();
    return proposed.length;
  }

  // ─── Calcul de la moyenne de lecture ────────────────────────────

  /// Moyenne de lecture en CARACTÈRES par jour, sur les 7 jours qui précèdent
  /// aujourd'hui (aujourd'hui exclu). [surahs] donne les caractères de chaque
  /// verset ; [now] permet de simuler la date dans les tests.
  ///
  /// Pas encore utilisée pour choisir les challenges : le branchement se fait à
  /// l'étape suivante. Elle remplacera _averageLastWeek (en versets).
  Future<double> averageCharsLastWeek(Map<int, ChallengeSurah> surahs,
      {DateTime? now}) async {
    final today = (now ?? DateTime.now()).toIso8601String().substring(0, 10);
    final dates = ReadingAverage.windowDates(today);
    final reads = await ReadingLogRepository()
        .getReadVersesBetween(dates.first, dates.last);
    return ReadingAverage.charsPerDay(
        reads: reads, surahs: surahs, today: today);
  }

  Future<int> _averageLastWeek() async {
    final readingLogRepo = ReadingLogRepository();
    final counts = await readingLogRepo.getLast7DaysCounts();
    final total = counts.skip(1).take(6).fold(0, (s, c) => s + c);
    return (total / 6).round();
  }

  // ─── Découpage en blocs ──────────────────────────────────────────

  List<int> _decoupageBlocs(int totalVersets, int moyenneLecture) {
    if (totalVersets <= 0) return [1];
    int tailleCible = moyenneLecture.clamp(10, 60);
    if (totalVersets <= (tailleCible * 1.5).round()) {
      return [totalVersets];
    }
    int k = (totalVersets / tailleCible).ceil();
    while (k > 1 && totalVersets / k < 10) {
      k--;
    }
    int base = totalVersets ~/ k;
    int reste = totalVersets % k;
    List<int> blocs = [];
    for (int i = 0; i < k; i++) {
      blocs.add(i < reste ? base + 1 : base);
    }
    return blocs;
  }

  // ─── Sélection du prochain bloc ─────────────────────────────────

  /// Retourne le prochain bloc à proposer (surah, start, end) ou null si tout est terminé.
  /// On ne regarde plus verse_progress : on consulte uniquement challenge_blocks.
  Future<Map<String, dynamic>?> _selectNext(
      List<Map<String, dynamic>> allSurahs) async {
    await _loadSurahOrder();

    // Récupérer tous les blocs déjà proposés (clé "surah_start_end")
    final proposedSet = await _blockRepo.getProposedBlocksSet();

    // Calculer la moyenne une seule fois (elle ne change pas pendant la boucle)
    final avg = await _averageLastWeek();

    // Parcourir les sourates dans l'ordre de longueur
    for (int n in _surahOrder) {
      final surahData = allSurahs.firstWhere(
        (s) => s['surah'] == n,
        orElse: () => throw Exception('Sourate $n introuvable'),
      );
      final totalVersets = surahData['total_verses'] as int;
      final name = surahData['name'] as String;

      // Générer les blocs de cette sourate
      final blocs = _decoupageBlocs(totalVersets, avg);
      int cumul = 0;
      for (int size in blocs) {
        final start = cumul + 1;
        final end = cumul + size;
        final key = '${n}_${start}_$end';
        if (!proposedSet.contains(key)) {
          return {
            'surah': n,
            'name': name,
            'total_verses': totalVersets,
            'start': start,
            'end': end,
          };
        }
        cumul = end;
      }
    }

    // Tous les blocs ont été proposés → reset du cycle
    await _resetCycle();
    return null;
  }

  // ─── Création d'un challenge ────────────────────────────────────

  Future<ActiveChallenge?> createChallenge(
      {required List<Map<String, dynamic>> allSurahs}) async {
    await _loadSurahOrder();
    if (!await canDoMoreToday) return null;
    if (allSurahs.isEmpty) return null;

    final bloc = await _selectNext(allSurahs);
    if (bloc == null) return null;

    final n = bloc['surah'] as int;
    final start = bloc['start'] as int;
    final end = bloc['end'] as int;
    final totalVerses = bloc['total_verses'] as int;
    final name = bloc['name'] as String;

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

  Future<ActiveChallenge?> getActiveChallenge(
      List<Map<String, dynamic>> allSurahs) async {
    final blockId = await activeBlockId;
    if (blockId == null) return null;
    try {
      final block = await _blockRepo.getById(blockId);
      if (block == null) {
        await _setActive(null);
        return null;
      }
      final s = allSurahs.firstWhere((s) => s['surah'] == block.surah);
      final totalVerses = s['total_verses'] as int;
      final name = s['name'] as String;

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
      final day = DateTime.now().subtract(Duration(days: i));
      await _state.remove('ch_count_${day.toIso8601String().substring(0, 10)}');
    }
  }

  // ─── Statut pour la page d'ordre ────────────────────────────────

  Future<List<int>> getSurahOrder() async {
    await _loadSurahOrder();
    return List.from(_surahOrder);
  }

  /// Retourne le statut d'une sourate : combien de blocs proposés / complétés.
  Future<Map<String, dynamic>> getSurahStatus(int surahNumber,
      {required List<Map<String, dynamic>> allSurahs}) async {
    final proposedSet = await _blockRepo.getProposedBlocksSet();
    final completedSet = await _blockRepo.getCompletedBlocksSet();

    final surahData = allSurahs.firstWhere((s) => s['surah'] == surahNumber);
    final totalVersets = surahData['total_verses'] as int;
    final avg = await _averageLastWeek();
    final blocs = _decoupageBlocs(totalVersets, avg);

    int proposed = 0;
    int completed = 0;
    int cumul = 0;
    for (int size in blocs) {
      final start = cumul + 1;
      final end = cumul + size;
      final key = '${surahNumber}_${start}_$end';
      if (proposedSet.contains(key)) proposed++;
      if (completedSet.contains(key)) completed++;
      cumul = end;
    }

    return {
      'proposed': proposed > 0,
      'done': completed == blocs.length && blocs.isNotEmpty,
      'proposedCount': proposed,
      'completedCount': completed,
      'totalBlocks': blocs.length,
    };
  }
}