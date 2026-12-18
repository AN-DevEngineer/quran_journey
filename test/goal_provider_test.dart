import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_journey/database/repositories/app_state_repository.dart';
import 'package:quran_journey/database/repositories/goal_repository.dart';
import 'package:quran_journey/database/repositories/goal_verse_read_repository.dart';
import 'package:quran_journey/database/repositories/reading_log_repository.dart';
import 'package:quran_journey/database/repositories/verse_repository.dart';
import 'package:quran_journey/models/goal.dart';
import 'package:quran_journey/models/juz.dart';
import 'package:quran_journey/models/surah.dart';
import 'package:quran_journey/providers/goal_provider.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:quran_journey/providers/quran_provider.dart';
import 'package:quran_journey/utils/goal_planner.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Test d'intégration : le vrai code des objectifs et du cochage, sur une vraie
// base SQLite temporaire (jamais ta vraie base), avec un petit « Coran » de
// test à la place du fichier quran.json.
//
// Si `flutter test` dit que libsqlite3 est introuvable :
//   sudo apt install libsqlite3-dev
//
// Le Coran de test : 3 sourates de 4 versets (10 caractères chacun).
//   juz 1 : 1:1 → 2:2   (6 versets)
//   juz 2 : 2:3 → 3:1   (3 versets)
//   juz 3 : 3:2 → 3:4   (3 versets)
// L'objectif [1, 3] sur 3 jours = 9 versets, 30 caractères par jour.

class _FakeQuran extends QuranNotifier {
  final List<Surah> data;
  _FakeQuran(this.data);

  @override
  Future<List<Surah>> build() async => data;
}

Surah _surah(int number) => Surah.fromJson({
      'surah': number,
      'name': 'S$number',
      'verses': [
        {'verse': 0, 'text': 'basmala', 'total_chars': 5},
        for (var v = 1; v <= 4; v++)
          {'verse': v, 'text': 'v', 'total_chars': 10},
      ],
    }, {});

Juz _juz(int number, int fromSurah, int fromVerse, int toSurah, int toVerse) =>
    Juz.fromJson({
      'juz_number': number,
      'start': {'surah': fromSurah, 'verse': fromVerse},
      'end': {'surah': toSurah, 'verse': toVerse},
    });

String _today() => DateTime.now().toIso8601String().substring(0, 10);

List<String> _keys(GoalExtract e) => e.verses.map((v) => v.key).toList();

void main() {
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('quran_journey_test_');
    await databaseFactoryFfi.setDatabasesPath(tempDir.path);
  });

  tearDownAll(() async {
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  /// Un conteneur Riverpod avec le Coran de test, sur une base remise à zéro.
  Future<ProviderContainer> makeContainer() async {
    final container = ProviderContainer(
      overrides: [
        quranProvider
            .overrideWith(() => _FakeQuran([_surah(1), _surah(2), _surah(3)])),
        juzHizbProvider.overrideWith((ref) async => JuzHizbData(
              [_juz(1, 1, 1, 2, 2), _juz(2, 2, 3, 3, 1), _juz(3, 3, 2, 3, 4)],
              [],
            )),
      ],
    );
    addTearDown(container.dispose);
    await container.read(progressProvider.future);
    await container.read(progressProvider.notifier).resetAll();
    container.listen(goalProvider, (previous, next) {});
    return container;
  }

  Future<GoalState> stateOf(ProviderContainer c) =>
      c.read(goalProvider.future);

  test('sans objectif : état vide', () async {
    final c = await makeContainer();
    final s = await stateOf(c);

    expect(s.hasActiveGoal, isFalse);
    expect(s.progress, isNull);
    expect(s.extract.isEmpty, isTrue);
    expect(s.history, isEmpty);
  });

  test('créer un objectif calcule et enregistre l\'extrait du jour', () async {
    final c = await makeContainer();
    final goal = await c
        .read(goalProvider.notifier)
        .createGoal(juz: [3, 1], days: 3);
    final s = await stateOf(c);

    expect(goal.juz, [1, 3]);
    expect(s.goal!.id, goal.id);
    expect(s.goal!.startDate, _today());
    expect(s.goal!.endDate, GoalPlanner.endDateFor(_today(), 3));
    expect(s.progress!.totalVerses, 9);
    expect(s.progress!.daysLeft, 3);
    expect(s.progress!.dayIndex, 1);
    expect(s.progress!.fraction, 0);

    // 90 caractères sur 3 jours = 30 par jour = 3 versets entiers.
    expect(_keys(s.extract), ['1_1', '1_2', '1_3']);
    expect(
      await GoalRepository().getExtract(goal.id!, _today()),
      const GoalExtractRange(
          startSurah: 1, startVerse: 1, endSurah: 1, endVerse: 3),
    );
  });

  test('les créations invalides sont refusées', () async {
    final c = await makeContainer();
    final notifier = c.read(goalProvider.notifier);

    await expectLater(notifier.createGoal(juz: [], days: 3), throwsArgumentError);
    await expectLater(
        notifier.createGoal(juz: [31], days: 3), throwsArgumentError);
    await expectLater(
        notifier.createGoal(juz: [1], days: 0), throwsArgumentError);
    await expectLater(
        notifier.createGoal(juz: [1], days: 32), throwsArgumentError);

    // Un seul objectif actif à la fois.
    await notifier.createGoal(juz: [1], days: 3);
    await expectLater(
        notifier.createGoal(juz: [2], days: 3), throwsStateError);
  });

  test('cocher l\'extrait fait avancer l\'objectif et alimente le journal',
      () async {
    final c = await makeContainer();
    final goal = await c
        .read(goalProvider.notifier)
        .createGoal(juz: [1, 3], days: 3);
    final progress = c.read(progressProvider.notifier);

    for (final v in (await stateOf(c)).extract.verses) {
      await progress.toggleInGoal(goal.id!, v.surah, v.verse);
    }
    final s = await stateOf(c);

    expect(s.readKeys, {'1_1', '1_2', '1_3'});
    expect(s.progress!.readVerses, 3);
    expect(s.isExtractDone, isTrue);

    // Mémoire de l'objectif, journal de lecture et progression globale.
    expect(await GoalVerseReadRepository().countReadOnDate(goal.id!, _today()), 3);
    expect(await ReadingLogRepository().getReadCountForDate(_today()), 3);
    expect(await VerseRepository().isVerseRead(1, 1), isTrue);
  });

  test('décocher retire le verset de l\'objectif mais pas du journal',
      () async {
    final c = await makeContainer();
    final goal = await c
        .read(goalProvider.notifier)
        .createGoal(juz: [1, 3], days: 3);
    final progress = c.read(progressProvider.notifier);

    await progress.toggleInGoal(goal.id!, 1, 1); // coche
    expect((await stateOf(c)).readKeys, {'1_1'});

    await progress.toggleInGoal(goal.id!, 1, 1); // décoche
    expect((await stateOf(c)).readKeys, isEmpty);
    expect(await VerseRepository().isVerseRead(1, 1), isFalse);
    expect(await ReadingLogRepository().getReadCountForDate(_today()), 1);
  });

  test('l\'extrait reste figé pendant la journée', () async {
    final c = await makeContainer();
    final notifier = c.read(goalProvider.notifier);
    final goal = await notifier.createGoal(juz: [1, 3], days: 3);
    final before = _keys((await stateOf(c)).extract);

    await c.read(progressProvider.notifier).toggleInGoal(goal.id!, 1, 1);
    await notifier.refresh();

    expect(_keys((await stateOf(c)).extract), before);
  });

  test('« Lire la suite » remplace l\'extrait affiché par le suivant', () async {
    final c = await makeContainer();
    final notifier = c.read(goalProvider.notifier);
    final goal = await notifier.createGoal(juz: [1, 3], days: 3);

    // Refusé tant que l'extrait du jour n'est pas lu.
    expect(await notifier.extendTodayExtract(), isFalse);

    await c
        .read(progressProvider.notifier)
        .markVersesAsReadInGoal(goal.id!, 1, [1, 2, 3]);
    expect((await stateOf(c)).isExtractDone, isTrue);

    // Reste 60 caractères ; demain = 2 jours restants → part de 30 = 3 versets.
    expect(await notifier.extendTodayExtract(), isTrue);
    final s = await stateOf(c);

    // Seul le nouvel extrait est affiché : l'extrait terminé n'en fait plus partie.
    expect(_keys(s.extract), ['1_4', '2_1', '2_2']);
    expect(s.extract.segments, [GoalSegment(1, 4, 4), GoalSegment(2, 1, 2)]);
    expect(s.isExtractDone, isFalse);
    expect(
      await GoalRepository().getExtract(goal.id!, _today()),
      const GoalExtractRange(
          startSurah: 1, startVerse: 4, endSurah: 2, endVerse: 2),
    );

    // Les versets de l'extrait terminé restent comptés dans l'objectif.
    expect(s.readKeys, {'1_1', '1_2', '1_3'});
    expect(s.progress!.readVerses, 3);

    // On peut enchaîner : terminer ce deuxième extrait puis demander le suivant.
    await c
        .read(progressProvider.notifier)
        .markVersesAsReadInGoal(goal.id!, 1, [4]);
    await c
        .read(progressProvider.notifier)
        .markVersesAsReadInGoal(goal.id!, 2, [1, 2]);
    expect((await stateOf(c)).isExtractDone, isTrue);
    expect(await notifier.extendTodayExtract(), isTrue);
    expect(_keys((await stateOf(c)).extract), ['3_2']);
  });

  test('lire tous les versets termine l\'objectif', () async {
    final c = await makeContainer();
    final goal = await c
        .read(goalProvider.notifier)
        .createGoal(juz: [1, 3], days: 3);
    final progress = c.read(progressProvider.notifier);

    await progress.markVersesAsReadInGoal(goal.id!, 1, [1, 2, 3, 4]);
    await progress.markVersesAsReadInGoal(goal.id!, 2, [1, 2]);
    await progress.markVersesAsReadInGoal(goal.id!, 3, [2, 3, 4]);
    final s = await stateOf(c);

    expect(s.hasActiveGoal, isFalse);
    expect(s.extract.isEmpty, isTrue);
    expect(s.history.first.id, goal.id);
    expect(s.history.first.status, GoalStatus.completed);
    expect(s.history.first.closedDate, _today());
  });

  test('abandonner un objectif le range dans l\'historique', () async {
    final c = await makeContainer();
    final notifier = c.read(goalProvider.notifier);
    final goal = await notifier.createGoal(juz: [1], days: 5);

    await notifier.abandonGoal();
    final s = await stateOf(c);

    expect(s.hasActiveGoal, isFalse);
    expect(s.history.first.id, goal.id);
    expect(s.history.first.status, GoalStatus.abandoned);
  });

  test('l\'app laisse au worker où reprendre et si l\'extrait est terminé',
      () async {
    final c = await makeContainer();
    final state = AppStateRepository();
    final goal = await c
        .read(goalProvider.notifier)
        .createGoal(juz: [1, 3], days: 3);

    // Rien de lu : on reprend au tout début de l'objectif.
    await stateOf(c);
    expect(await state.get('goal_resume_label'), 'S1 1');
    expect(await state.get('goal_extract_done_date'), isNull);

    // Extrait du jour lu (S1 1 → 3) : on reprend au verset suivant.
    await c
        .read(progressProvider.notifier)
        .markVersesAsReadInGoal(goal.id!, 1, [1, 2, 3]);
    await stateOf(c);
    expect(await state.get('goal_resume_label'), 'S1 4');
    expect(await state.get('goal_extract_done_date'), _today());

    // Objectif abandonné : plus rien à rappeler.
    await c.read(goalProvider.notifier).abandonGoal();
    expect(await state.get('goal_resume_label'), isNull);
  });

  test('créer un objectif après 7h évite un rappel du matin immédiat',
      () async {
    final c = await makeContainer();
    await c.read(goalProvider.notifier).createGoal(juz: [1], days: 3);

    final marker =
        await AppStateRepository().get('goal_am_sent_${_today()}');
    if (DateTime.now().hour >= 7) {
      expect(marker, isNotNull);
    } else {
      expect(marker, isNull);
    }
  });

  test('un objectif dont la date de fin est dépassée expire', () async {
    final c = await makeContainer();
    final id = await GoalRepository().insertGoal(const Goal(
      juz: [1],
      startDate: '2020-01-01',
      endDate: '2020-01-03',
    ));

    await c.read(goalProvider.notifier).refresh();
    final s = await stateOf(c);

    expect(s.hasActiveGoal, isFalse);
    expect(s.history.first.id, id);
    expect(s.history.first.status, GoalStatus.expired);
  });
}
