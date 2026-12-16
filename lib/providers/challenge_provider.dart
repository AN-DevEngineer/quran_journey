import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_journey/database/repositories/aggregate_repository.dart';
import 'package:quran_journey/database/repositories/app_state_repository.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:quran_journey/utils/challenge_service.dart';
import 'package:quran_journey/providers/quran_provider.dart';

class ChallengeState {
  final ActiveChallenge? activeChallenge;
  final int todayCount;      // challenges créés aujourd'hui
  final int todayCompleted;  // challenges complétés aujourd'hui
  final int proposedCount;
  final bool isCompleted;

  const ChallengeState({
    this.activeChallenge,
    this.todayCount = 0,
    this.todayCompleted = 0,
    this.proposedCount = 0,
    this.isCompleted = false,
  });
}

final challengeProvider =
    AsyncNotifierProvider<ChallengeNotifier, ChallengeState>(ChallengeNotifier.new);

class ChallengeNotifier extends AsyncNotifier<ChallengeState> {
  late ChallengeService _service;
  late AggregateRepository _aggRepo;
  late AppStateRepository _stateRepo;

  /// Empêche de programmer plusieurs fois la création auto dans la même vie du notifier.
  bool _autoCreateScheduled = false;

  @override
  Future<ChallengeState> build() async {
    ref.watch(progressProvider);
    _service = ChallengeService();
    _aggRepo = AggregateRepository();
    _stateRepo = AppStateRepository();
    await _service.init();
    return _buildState();
  }

  Future<List<Map<String, dynamic>>> _allSurahs() async {
    final surahs = await ref.read(quranProvider.future);
    return surahs
        .map((s) => {
              'surah': s.surah,
              'name': s.name,
              'total_verses': s.totalVerses,
            })
        .toList();
  }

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

    final canCreate = await _service.canDoMoreToday;
    if (!canCreate) return false;

    await _service.createChallenge(allSurahs: await _allSurahs());
    await _stateRepo.set(autoKey, '1');
    return true;
  }

  /// Programme la création automatique d'un challenge après un délai.
  /// Ne s'exécute qu'une seule fois par vie du notifier.
  void _scheduleAutoCreate() {
    if (_autoCreateScheduled) return;
    _autoCreateScheduled = true;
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
    var active = await _service.getActiveChallenge(await _allSurahs());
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

    final result = ChallengeState(
      activeChallenge: active,
      todayCount: await _service.todayCount,
      todayCompleted: todayCompleted,
      proposedCount: await _service.proposedCount,
      isCompleted: isCompleted,
    );

    // Programme la création auto après un délai (n'a pas d'effet immédiat sur l'UI)
    _scheduleAutoCreate();

    return result;
  }

  Future<void> createChallenge() async {
    await _service.createChallenge(allSurahs: await _allSurahs());
    state = AsyncData(await _buildState());
  }

  Future<void> markCompleted(int surahNumber, int totalVerses,
      {int? durationSeconds}) async {
    final active = await _service.getActiveChallenge(await _allSurahs());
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