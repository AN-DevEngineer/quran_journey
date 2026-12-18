// goal_provider.dart
//
// Assemble ce que l'écran des objectifs a besoin de savoir :
//  - l'objectif actif (ou aucun) et l'historique des précédents ;
//  - la suite de versets de l'objectif et ce qui en est lu ;
//  - l'extrait du jour (calculé une fois par jour puis figé) ;
//  - l'avancement et le rythme.
//
// Les calculs sont dans GoalPlanner (logique pure). Ici on ne fait que lire et
// écrire la base, et brancher le tout.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_journey/database/repositories/app_state_repository.dart';
import 'package:quran_journey/database/repositories/goal_repository.dart';
import 'package:quran_journey/database/repositories/goal_verse_read_repository.dart';
import 'package:quran_journey/models/goal.dart';
import 'package:quran_journey/models/surah.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:quran_journey/providers/quran_provider.dart';
import 'package:quran_journey/utils/goal_format.dart';
import 'package:quran_journey/utils/goal_notification_planner.dart';
import 'package:quran_journey/utils/goal_planner.dart';

// ── State ─────────────────────────────────────────────────────────────────
class GoalState {
  /// L'objectif en cours, ou null s'il n'y en a pas.
  final Goal? goal;

  /// Tous les versets de l'objectif, dans l'ordre de lecture.
  final List<GoalVerse> sequence;

  /// Versets déjà lus dans cet objectif (clés "sourate_verset").
  final Set<String> readKeys;

  /// Avancement et rythme (null sans objectif actif).
  final GoalProgress? progress;

  /// Extrait du jour (vide sans objectif actif).
  final GoalExtract extract;

  /// Objectifs passés (terminés, expirés, abandonnés), du plus récent au plus
  /// ancien. Quand un objectif vient d'être terminé, il est en tête avec
  /// closedDate = aujourd'hui.
  final List<Goal> history;

  const GoalState({
    this.goal,
    this.sequence = const [],
    this.readKeys = const {},
    this.progress,
    this.extract = GoalExtract.empty,
    this.history = const [],
  });

  bool get hasActiveGoal => goal != null;

  /// Vrai quand tout l'extrait du jour est lu (la suite peut être proposée).
  bool get isExtractDone =>
      goal != null && !extract.isEmpty && extract.isReadIn(readKeys);
}

// ── Provider ──────────────────────────────────────────────────────────────
final goalProvider =
    AsyncNotifierProvider<GoalNotifier, GoalState>(GoalNotifier.new);

class GoalNotifier extends AsyncNotifier<GoalState> {
  final GoalRepository _goalRepo = GoalRepository();
  final GoalVerseReadRepository _readRepo = GoalVerseReadRepository();
  final AppStateRepository _stateRepo = AppStateRepository();

  @override
  Future<GoalState> build() async {
    // L'état de progression est remplacé après chaque coche (quel que soit le
    // chemin) : on suit ce signal pour rester à jour sans appel manuel.
    ref.watch(progressProvider);
    return _load();
  }

  String _today() => DateTime.now().toIso8601String().substring(0, 10);

  Future<GoalState> _load() async {
    final today = _today();
    final goal = await _goalRepo.getActiveGoal();
    if (goal == null) {
      await _stateRepo.remove(_resumeLabelKey);
      return GoalState(history: await _goalRepo.getHistory());
    }

    // Les sourates et les juz ne changent jamais : seuls les drapeaux « lu »
    // bougent, et l'objectif a sa propre mémoire. On lit donc une fois.
    final surahs = await ref.read(quranProvider.future);
    final juzData = await ref.read(juzHizbProvider.future);

    final sequence = GoalPlanner.buildSequence(
      surahs: surahs,
      juzList: juzData.juzList,
      selectedJuz: goal.juz,
    );
    final readKeys = await _readRepo.getReadKeys(goal.id!);
    final progress = GoalPlanner.progress(
      sequence: sequence,
      readKeys: readKeys,
      startDate: goal.startDate,
      endDate: goal.endDate,
      today: today,
    );

    // Fin de vie de l'objectif : terminé, ou date de fin dépassée.
    if (progress.pace == GoalPace.done) {
      await _goalRepo.setStatus(goal.id!, GoalStatus.completed, today);
      return GoalState(history: await _goalRepo.getHistory());
    }
    if (progress.daysLeft == 0) {
      await _goalRepo.setStatus(goal.id!, GoalStatus.expired, today);
      return GoalState(history: await _goalRepo.getHistory());
    }

    final extract = await _todayExtract(
      goal: goal,
      sequence: sequence,
      readKeys: readKeys,
      daysLeft: progress.daysLeft,
      today: today,
    );

    await _updateNotificationData(
      surahs: surahs,
      sequence: sequence,
      readKeys: readKeys,
      extract: extract,
      today: today,
    );

    return GoalState(
      goal: goal,
      sequence: sequence,
      readKeys: readKeys,
      progress: progress,
      extract: extract,
      history: await _goalRepo.getHistory(),
    );
  }

  // Clés d'app_state lues par le worker des notifications (le worker ne charge
  // pas le Coran : on lui laisse ici de quoi composer ses rappels).
  static const _resumeLabelKey = 'goal_resume_label';
  static const _extractDoneKey = 'goal_extract_done_date';

  /// Enregistre « où reprendre » (premier verset non lu, ex. « An-Nur 1 ») et,
  /// quand l'extrait du jour est terminé, la date du jour.
  Future<void> _updateNotificationData({
    required List<Surah> surahs,
    required List<GoalVerse> sequence,
    required Set<String> readKeys,
    required GoalExtract extract,
    required String today,
  }) async {
    final next = sequence.indexWhere((v) => !readKeys.contains(v.key));
    if (next != -1) {
      final names = {for (final s in surahs) s.surah: s.name};
      await _stateRepo.set(
        _resumeLabelKey,
        GoalFormat.extractLabel(GoalExtract([sequence[next]]), names),
      );
    }
    if (!extract.isEmpty && extract.isReadIn(readKeys)) {
      await _stateRepo.set(_extractDoneKey, today);
    }
  }

  /// L'extrait du jour : relu en base s'il existe déjà (il reste figé toute la
  /// journée), sinon calculé puis enregistré.
  Future<GoalExtract> _todayExtract({
    required Goal goal,
    required List<GoalVerse> sequence,
    required Set<String> readKeys,
    required int daysLeft,
    required String today,
  }) async {
    final saved = await _goalRepo.getExtract(goal.id!, today);
    if (saved != null) {
      final slice = _sliceOf(sequence, saved);
      if (slice != null) return slice;
    }

    final proposed = GoalPlanner.proposeExtract(
      sequence: sequence,
      readKeys: readKeys,
      daysLeft: daysLeft,
    );
    if (proposed.isEmpty) return proposed;

    await _goalRepo.saveExtract(
      goal.id!,
      today,
      GoalExtractRange(
        startSurah: proposed.first!.surah,
        startVerse: proposed.first!.verse,
        endSurah: proposed.last!.surah,
        endVerse: proposed.last!.verse,
      ),
    );
    return proposed;
  }

  /// Retrouve dans la séquence les versets d'une plage enregistrée. Retourne
  /// null si la plage ne correspond plus à la séquence (alors on recalcule).
  GoalExtract? _sliceOf(List<GoalVerse> sequence, GoalExtractRange r) {
    final i = sequence.indexWhere(
        (v) => v.surah == r.startSurah && v.verse == r.startVerse);
    final j =
        sequence.indexWhere((v) => v.surah == r.endSurah && v.verse == r.endVerse);
    if (i == -1 || j == -1 || j < i) return null;
    return GoalExtract(sequence.sublist(i, j + 1));
  }

  // ── Actions ─────────────────────────────────────────────────────────────

  /// Crée un objectif qui commence aujourd'hui (jour 1).
  /// [juz] : numéros de 1 à 30, [days] : durée de 1 à 31 jours.
  /// Un seul objectif actif à la fois : abandonne ou termine le précédent.
  Future<Goal> createGoal({required List<int> juz, required int days}) async {
    if (juz.isEmpty) throw ArgumentError('Choisis au moins un juz');
    if (juz.any((n) => n < 1 || n > 30)) {
      throw ArgumentError('Les juz vont de 1 à 30');
    }
    if (days < 1 || days > 31) {
      throw ArgumentError('La durée va de 1 à 31 jours');
    }
    if (await _goalRepo.getActiveGoal() != null) {
      throw StateError('Un objectif est déjà en cours');
    }

    final today = _today();
    final goal = Goal(
      juz: (juz.toSet().toList()..sort()),
      startDate: today,
      endDate: GoalPlanner.endDateFor(today, days),
    );
    final id = await _goalRepo.insertGoal(goal);

    // Objectif créé en cours de journée, après l'heure du rappel du matin :
    // inutile de le rappeler dans les minutes qui suivent, tu viens de le voir.
    if (DateTime.now().hour >= GoalNotificationPlanner.morningHour) {
      await _stateRepo.set(
          '${GoalNotificationPlanner.morningKey}_sent_$today', '1');
    }

    ref.invalidateSelf();
    await future;

    return Goal(
      id: id,
      juz: goal.juz,
      startDate: goal.startDate,
      endDate: goal.endDate,
    );
  }

  /// Arrête l'objectif en cours (il reste dans l'historique).
  Future<void> abandonGoal() async {
    final goal = await _goalRepo.getActiveGoal();
    if (goal == null) return;
    await _goalRepo.setStatus(goal.id!, GoalStatus.abandoned, _today());
    ref.invalidateSelf();
    await future;
  }

  /// « Lire la suite » : remplace l'extrait affiché par le suivant (une part de
  /// la taille d'une journée de demain). Les versets de l'extrait terminé
  /// restent comptés dans l'objectif mais ne sont plus affichés.
  /// Retourne false si ce n'est pas possible (pas d'objectif, extrait du jour
  /// pas encore terminé, ou plus rien à lire).
  Future<bool> extendTodayExtract() async {
    // `await future` : on attend l'état le plus récent (une coche toute
    // fraîche peut encore être en train d'être prise en compte).
    final s = await future;
    final goal = s.goal;
    final progress = s.progress;
    if (goal == null || progress == null) return false;
    if (!s.isExtractDone) return false;

    final more = GoalPlanner.proposeMore(
      sequence: s.sequence,
      readKeys: s.readKeys,
      daysLeft: progress.daysLeft,
    );
    if (more.isEmpty) return false;

    await _goalRepo.saveExtract(
      goal.id!,
      _today(),
      GoalExtractRange(
        startSurah: more.first!.surah,
        startVerse: more.first!.verse,
        endSurah: more.last!.surah,
        endVerse: more.last!.verse,
      ),
    );
    ref.invalidateSelf();
    await future;
    return true;
  }

  /// Force un recalcul (par exemple au retour dans l'app après minuit).
  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }
}
