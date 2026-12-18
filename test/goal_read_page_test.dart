import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_journey/models/goal.dart';
import 'package:quran_journey/models/juz.dart';
import 'package:quran_journey/models/surah.dart';
import 'package:quran_journey/providers/goal_provider.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:quran_journey/providers/quran_provider.dart';
import 'package:quran_journey/screens/goal/goal_read_page.dart';
import 'package:quran_journey/utils/goal_planner.dart';

// Tests de la page de lecture de l'extrait, sans base de données : les
// providers sont remplacés par de faux qui mémorisent ce qu'on leur demande.
//
// Le Coran de test : 3 sourates de 4 versets (10 caractères chacun), nommées
// S1, S2, S3 ; le texte du verset n de la sourate s est « vs:n ».
// L'objectif [1, 3] sur 3 jours : l'extrait du jour est S1 versets 1 → 3.

class _FakeQuran extends QuranNotifier {
  final List<Surah> data;
  int reloads = 0;
  _FakeQuran(this.data);

  @override
  Future<List<Surah>> build() async => data;

  @override
  Future<void> reload() async {
    reloads++;
  }
}

class _FakeProgress extends ProgressNotifier {
  // Chaque action est mémorisée sous forme de texte simple :
  //   toggled  : "objectif:sourate:verset"
  //   unmarked : "sourate:verset,verset"
  //   marked   : "objectif:sourate:verset,verset"
  final toggled = <String>[];
  final unmarked = <String>[];
  final marked = <String>[];

  @override
  Future<ProgressState> build() async => const ProgressState();

  @override
  Future<bool> toggleInGoal(int goalId, int surah, int verse) async {
    toggled.add('$goalId:$surah:$verse');
    return true;
  }

  @override
  Future<void> unmarkVerses(int surah, List<int> verses) async {
    unmarked.add('$surah:${verses.join(',')}');
  }

  @override
  Future<void> markVersesAsReadInGoal(
      int goalId, int surah, List<int> verses) async {
    marked.add('$goalId:$surah:${verses.join(',')}');
  }
}

class _FakeGoal extends GoalNotifier {
  final GoalState initial;
  final bool extendResult;
  int extendCalls = 0;

  _FakeGoal(this.initial, {this.extendResult = true});

  @override
  Future<GoalState> build() async => initial;

  @override
  Future<bool> extendTodayExtract() async {
    extendCalls++;
    return extendResult;
  }

  /// Simule le passage à l'extrait suivant (ce que fait « Lire la suite »).
  void replaceState(GoalState next) {
    state = AsyncData(next);
  }
}

Surah _surah(int number, [Map<String, bool> progress = const {}]) =>
    Surah.fromJson({
      'surah': number,
      'name': 'S$number',
      'verses': [
        {'verse': 0, 'text': 'basmala', 'total_chars': 5},
        for (var v = 1; v <= 4; v++)
          {'verse': v, 'text': 'v$number:$v', 'total_chars': 10},
      ],
    }, progress);

Juz _juz(int number, int fromSurah, int fromVerse, int toSurah, int toVerse) =>
    Juz.fromJson({
      'juz_number': number,
      'start': {'surah': fromSurah, 'verse': fromVerse},
      'end': {'surah': toSurah, 'verse': toVerse},
    });

List<Juz> _juzList() =>
    [_juz(1, 1, 1, 2, 2), _juz(2, 2, 3, 3, 1), _juz(3, 3, 2, 3, 4)];

String _today() => DateTime.now().toIso8601String().substring(0, 10);

/// Objectif [1, 3] sur 3 jours, au jour 1. [read] = versets lus dans l'objectif.
GoalState _activeState({Set<String> read = const {}}) {
  final surahs = [_surah(1), _surah(2), _surah(3)];
  final sequence = GoalPlanner.buildSequence(
      surahs: surahs, juzList: _juzList(), selectedJuz: [1, 3]);
  final progress = GoalPlanner.progress(
    sequence: sequence,
    readKeys: read,
    startDate: '2026-06-01',
    endDate: '2026-06-03',
    today: '2026-06-01',
  );
  // Extrait fixé avant toute lecture : S1 1 → 3.
  final extract = GoalPlanner.proposeExtract(
      sequence: sequence, readKeys: const {}, daysLeft: progress.daysLeft);
  return GoalState(
    goal: const Goal(
        id: 1, juz: [1, 3], startDate: '2026-06-01', endDate: '2026-06-03'),
    sequence: sequence,
    readKeys: read,
    progress: progress,
    extract: extract,
  );
}

/// Affiche la page avec de faux providers ; retourne les faux pour contrôle.
Future<({_FakeGoal goal, _FakeProgress progress, _FakeQuran quran})> _pump(
  WidgetTester tester,
  GoalState state, {
  Map<String, bool> surah1Progress = const {},
  bool extendResult = true,
}) async {
  tester.view.physicalSize = const Size(900, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final goal = _FakeGoal(state, extendResult: extendResult);
  final progress = _FakeProgress();
  final quran =
      _FakeQuran([_surah(1, surah1Progress), _surah(2), _surah(3)]);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      goalProvider.overrideWith(() => goal),
      progressProvider.overrideWith(() => progress),
      quranProvider.overrideWith(() => quran),
    ],
    child: const MaterialApp(home: GoalReadPage()),
  ));
  await tester.pumpAndSettle();
  return (goal: goal, progress: progress, quran: quran);
}

void main() {
  testWidgets('affiche les versets de l\'extrait, sourate par sourate',
      (tester) async {
    final fakes = await _pump(tester, _activeState());

    expect(find.text('Extrait du jour'), findsOneWidget);
    expect(find.text('0/3 versets lus'), findsOneWidget);
    expect(find.text('S1'), findsOneWidget);
    expect(find.text('Sourate 1'), findsOneWidget);
    expect(find.text('basmala'), findsOneWidget); // l'extrait commence au verset 1
    expect(find.text('v1:1'), findsOneWidget);
    expect(find.text('v1:2'), findsOneWidget);
    expect(find.text('v1:3'), findsOneWidget);
    expect(find.text('v1:4'), findsNothing); // hors de l'extrait

    // Ni bandeau de fin, ni « cocher les restants » : rien n'est lu.
    expect(find.text('Lire la suite'), findsNothing);
    expect(find.textContaining('Cocher les'), findsNothing);
    expect(fakes.progress.unmarked, isEmpty);
  });

  testWidgets(
      'à l\'ouverture, décoche les versets lus en lecture libre mais absents de l\'objectif',
      (tester) async {
    // 1:1 et 1:2 sont lus en lecture libre ; seul 1:1 est dans l'objectif.
    final fakes = await _pump(
      tester,
      _activeState(read: {'1_1'}),
      surah1Progress: {'s1_v1': true, 's1_v2': true},
    );

    expect(fakes.progress.unmarked, ['1:2']);
    expect(fakes.quran.reloads, 1);
    // La page s'affiche ensuite normalement.
    expect(find.text('v1:2'), findsOneWidget);
    expect(find.text('1/3 versets lus'), findsOneWidget);
  });

  testWidgets('toucher un verset le coche dans l\'objectif', (tester) async {
    final fakes = await _pump(tester, _activeState());

    await tester.tap(find.text('v1:2'));
    await tester.pumpAndSettle();

    expect(fakes.progress.toggled, ['1:1:2']);
  });

  testWidgets('« Cocher les restants » demande confirmation puis coche',
      (tester) async {
    final fakes = await _pump(tester, _activeState(read: {'1_1'}));

    expect(find.text('Cocher les 2 restants'), findsOneWidget);
    await tester.tap(find.text('Cocher les 2 restants'));
    await tester.pumpAndSettle();
    expect(find.text('Cocher les versets restants ?'), findsOneWidget);
    expect(fakes.progress.marked, isEmpty);

    await tester.tap(find.text('Confirmer'));
    await tester.pumpAndSettle();

    expect(fakes.progress.marked, ['1:1:2,3']);
    expect(fakes.quran.reloads, 1);
  });

  testWidgets('extrait terminé : bandeau de réussite et « Lire la suite »',
      (tester) async {
    final fakes = await _pump(tester, _activeState(read: {'1_1', '1_2', '1_3'}));

    expect(find.text('3/3 versets lus'), findsOneWidget);
    expect(find.text('Extrait du jour terminé, Alhamdulillah !'), findsOneWidget);
    expect(find.textContaining('Cocher les'), findsNothing);

    await tester.tap(find.text('Lire la suite'));
    await tester.pumpAndSettle();

    expect(fakes.goal.extendCalls, 1);
  });

  testWidgets('« Lire la suite » : seul le nouvel extrait est affiché',
      (tester) async {
    final first = _activeState(read: {'1_1', '1_2', '1_3'});
    final fakes = await _pump(tester, first);

    // Extrait terminé : ses versets sont là, avec « Lire la suite ».
    expect(find.text('v1:1'), findsOneWidget);
    expect(find.text('v1:3'), findsOneWidget);
    expect(find.text('Lire la suite'), findsOneWidget);

    // L'extrait suivant remplace le premier (S1 4 → S2 2).
    final more = GoalPlanner.proposeMore(
      sequence: first.sequence,
      readKeys: first.readKeys,
      daysLeft: first.progress!.daysLeft,
    );
    fakes.goal.replaceState(GoalState(
      goal: first.goal,
      sequence: first.sequence,
      readKeys: first.readKeys,
      progress: first.progress,
      extract: more,
    ));
    await tester.pumpAndSettle();

    // Les versets de l'extrait terminé ne sont plus affichés...
    expect(find.text('v1:1'), findsNothing);
    expect(find.text('v1:2'), findsNothing);
    expect(find.text('v1:3'), findsNothing);
    // ... seuls ceux du nouvel extrait le sont.
    expect(find.text('v1:4'), findsOneWidget);
    expect(find.text('v2:1'), findsOneWidget);
    expect(find.text('v2:2'), findsOneWidget);
    expect(find.text('S2'), findsOneWidget);
    expect(find.text('0/3 versets lus'), findsOneWidget);
    expect(find.text('Extrait du jour terminé, Alhamdulillah !'), findsNothing);
  });

  testWidgets('« Lire la suite » prévient quand il n\'y a plus rien à lire',
      (tester) async {
    await _pump(tester, _activeState(read: {'1_1', '1_2', '1_3'}),
        extendResult: false);

    await tester.tap(find.text('Lire la suite'));
    await tester.pumpAndSettle();

    expect(find.text('Il n\'y a rien de plus à lire.'), findsOneWidget);
  });

  testWidgets('sans objectif : message et retour', (tester) async {
    await _pump(tester, const GoalState());

    expect(find.text('Aucun objectif en cours'), findsOneWidget);
    expect(find.text('Retour à l\'objectif'), findsOneWidget);
  });

  testWidgets('objectif terminé pendant la lecture : félicitations',
      (tester) async {
    await _pump(
      tester,
      GoalState(history: [
        Goal(
          id: 1,
          juz: const [1, 3],
          startDate: '2026-06-01',
          endDate: '2026-06-03',
          status: GoalStatus.completed,
          closedDate: _today(),
        ),
      ]),
    );

    expect(find.text('Objectif terminé, Alhamdulillah !'), findsOneWidget);
    expect(find.text('Juz 1, 3'), findsOneWidget);
  });
}
