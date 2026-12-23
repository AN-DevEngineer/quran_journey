import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_journey/database/repositories/aggregate_repository.dart';
import 'package:quran_journey/database/repositories/app_state_repository.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:quran_journey/utils/challenge_catalog.dart';
import 'package:quran_journey/utils/challenge_service.dart';
import 'package:quran_journey/providers/quran_provider.dart';

class ChallengeState {
  final ActiveChallenge? activeChallenge;
  final int todayCount;      // challenges créés aujourd'hui
  final int todayCompleted;  // challenges complétés aujourd'hui
  final int proposedCount; // sourates entièrement proposées dans le cycle
  final bool isCompleted;

  /// Peut-on créer un challenge maintenant (limite de 5 et budget du jour) ?
  final bool canCreate;

  const ChallengeState({
    this.activeChallenge,
    this.todayCount = 0,
    this.todayCompleted = 0,
    this.proposedCount = 0,
    this.isCompleted = false,
    this.canCreate = true,
  });
}

/// Faut-il programmer la création automatique du challenge ?
/// Oui à partir de 8h, si ce n'est pas déjà fait pour le jour de [now].
bool shouldScheduleAutoChallenge(DateTime now, String? scheduledDay) {
  if (now.hour < 8) return false;
  return scheduledDay != now.toIso8601String().substring(0, 10);
}

final challengeProvider =
    AsyncNotifierProvider<ChallengeNotifier, ChallengeState>(ChallengeNotifier.new);

class ChallengeNotifier extends AsyncNotifier<ChallengeState> {
  late ChallengeService _service;
  late AggregateRepository _aggRepo;
  late AppStateRepository _stateRepo;

  /// Jour pour lequel la création auto a déjà été programmée (une fois par jour,
  /// et non plus une fois par lancement de l'app).
  String? _autoScheduledDay;

  @override
  Future<ChallengeState> build() async {
    ref.watch(progressProvider);
    _service = ChallengeService();
    _aggRepo = AggregateRepository();
    _stateRepo = AppStateRepository();
    await _service.init();
    return _buildState();
  }

  /// Les sourates (caractères de chaque verset) pour choisir les challenges.
  Future<ChallengeCatalog> _catalog() async =>
      ChallengeCatalog.fromSurahs(await ref.read(quranProvider.future));

  /// Tente de créer automatiquement un challenge si les conditions sont remplies.
  /// Retourne true si un challenge a été créé.
  Future<bool> _maybeAutoCreateChallenge() async {
    final hour = DateTime.now().hour;
    if (hour < 8) return false;

    final today = DateTime.now().toIso8601String().substring(0, 10);
    final autoKey = 'challenge_auto_created_$today';

    final alreadyCreated = await _stateRepo.get(autoKey);
    if (alreadyCreated != null) return false;

    final active = await _service.activeBlockId;
    if (active != null) return false;

    // Limite de 5 par jour ET budget du jour.
    final canCreate = await _service.canCreateMore(await _catalog());
    if (!canCreate) return false;

    await _service.createChallenge(catalog: await _catalog());
    await _stateRepo.set(autoKey, '1');
    return true;
  }

  /// Programme la création automatique d'un challenge après un délai.
  /// Une fois par jour, et seulement à partir de 8h : avant, on réessaiera au
  /// prochain rafraîchissement.
  void _scheduleAutoCreate() {
    final now = DateTime.now();
    if (!shouldScheduleAutoChallenge(now, _autoScheduledDay)) return;
    _autoScheduledDay = now.toIso8601String().substring(0, 10);
    Future.delayed(const Duration(seconds: 5), () async {
      final created = await _maybeAutoCreateChallenge();
      if (created) {
        ref.invalidateSelf();
      }
    });
  }

  Future<ChallengeState> _buildState() async {
    // Reprendre un challenge expiré
    final expired = await _service.getExpiredChallenge();
    if (expired != null) await _service.resumeExpiredChallenge(expired);

    // Récupérer le challenge actif
    var active = await _service.getActiveChallenge(await _catalog());
    bool isCompleted = false;

    if (active != null && active.blockId != null) {
      isCompleted = await _service.isBlockCompleted(
        active.blockId!,
        active.partStart!,
        active.partEnd!,
      );
    }

    final today = DateTime.now().toIso8601String().substring(0, 10);
    final agg = await _aggRepo.getDay(today);
    final todayCompleted = agg?.challengesCompleted ?? 0;

    final catalog = await _catalog();
    final result = ChallengeState(
      activeChallenge: active,
      todayCount: await _service.todayCount,
      todayCompleted: todayCompleted,
      proposedCount: await _service.proposedSurahCount(catalog),
      isCompleted: isCompleted,
      canCreate: await _service.canCreateMore(catalog),
    );

    // Programme la création auto après un délai (n'a pas d'effet immédiat sur l'UI)
    _scheduleAutoCreate();

    return result;
  }

  Future<void> createChallenge() async {
    await _service.createChallenge(catalog: await _catalog());
    state = AsyncData(await _buildState());
  }

  Future<void> markCompleted(int surahNumber, int totalVerses,
      {int? durationSeconds}) async {
    final active = await _service.getActiveChallenge(await _catalog());
    if (active != null &&
        active.blockId != null &&
        await _service.isBlockCompleted(
            active.blockId!, active.partStart!, active.partEnd!)) {
      await _service.markChallengeCompleted(surahNumber,
          totalVerses: totalVerses, durationSeconds: durationSeconds);
      final today = DateTime.now().toIso8601String().substring(0, 10);
      await _aggRepo.incrementChallengesCompleted(today);
    }
    state = AsyncData(await _buildState());
  }

  Future<void> closeActive() async {
    await _service.closeActiveChallenge();
    state = AsyncData(await _buildState());
  }

  Future<void> reset() async {
    await _service.resetAll();
    state = AsyncData(await _buildState());
  }
}