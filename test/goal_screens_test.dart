import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_journey/models/goal.dart';
import 'package:quran_journey/models/juz.dart';
import 'package:quran_journey/models/surah.dart';
import 'package:quran_journey/providers/goal_provider.dart';
import 'package:quran_journey/providers/quran_provider.dart';
import 'package:quran_journey/screens/goal/goal_page.dart';
import 'package:quran_journey/utils/goal_planner.dart';
import 'package:quran_journey/widgets/goal_home_card.dart';

// Tests des écrans des objectifs, sans base de données : les providers sont
// remplacés par de faux, avec un petit « Coran » de test.
//   3 sourates de 4 versets (10 caractères chacun) nommées S1, S2, S3 ;
//   juz 1 : 1:1 → 2:2   juz 2 : 2:3 → 3:1   juz 3 : 3:2 → 3:4.
// L'objectif [1, 3] sur 3 jours = 9 versets, 30 caractères par jour.

class _FakeQuran extends QuranNotifier {
  final List<Surah> data;
  _FakeQuran(this.data);

  @override
  Future<List<Surah>> build() async => data;
}

/// Faux GoalNotifier : renvoie un état fixe et mémorise les actions demandées.
class _FakeGoal extends GoalNotifier {
  final GoalState initial;
  List<int>? createdJuz;
  int? createdDays;
  bool abandoned = false;

  _FakeGoal(this.initial);

  @override
  Future<GoalState> build() async => initial;

  @override
  Future<Goal> createGoal({required List<int> juz, required int days}) async {
    createdJuz = juz;
    createdDays = days;
    return Goal(
        id: 1, juz: juz, startDate: '2026-06-01', endDate: '2026-06-21');
  }

  @override
  Future<void> abandonGoal() async {
    abandoned = true;
  }

  @override
  Future<bool> extendTodayExtract() async => true;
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

List<Surah> _surahs() => [_surah(1), _surah(2), _surah(3)];
List<Juz> _juzList() =>
    [_juz(1, 1, 1, 2, 2), _juz(2, 2, 3, 3, 1), _juz(3, 3, 2, 3, 4)];

String _today() => DateTime.now().toIso8601String().substring(0, 10);

/// Un objectif [1, 3] sur 3 jours, au jour 1. [read] = versets déjà lus ; si
/// l'extrait est terminé il vaut S1 1 → 3.
GoalState _activeState({Set<String> read = const {}}) {
  final sequence = GoalPlanner.buildSequence(
      surahs: _surahs(), juzList: _juzList(), selectedJuz: [1, 3]);
  final progress = GoalPlanner.progress(
    sequence: sequence,
    readKeys: read,
    startDate: '2026-06-01',
    endDate: '2026-06-03',
    today: '2026-06-01',
  );
  // L'extrait du jour est calculé avant toute lecture : S1 1 → 3.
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

Future<void> _pump(WidgetTester tester, _FakeGoal fake, Widget home) async {
  // Écran haut : toute la page est visible sans défilement.
  tester.view.physicalSize = const Size(900, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      goalProvider.overrideWith(() => fake),
      quranProvider.overrideWith(() => _FakeQuran(_surahs())),
      juzHizbProvider
          .overrideWith((ref) async => JuzHizbData(_juzList(), [])),
    ],
    child: MaterialApp(home: home),
  ));
  await tester.pumpAndSettle();
}

Finder _juzCells() => find.byWidgetPredicate((w) =>
    w.key is ValueKey<String> &&
    (w.key as ValueKey<String>).value.startsWith('juz-'));

void main() {
  // ── Page Objectif : sans objectif ──────────────────────────────────────
  group('GoalPage sans objectif', () {
    testWidgets('propose 30 juz, et le bouton est inactif tant qu\'aucun n\'est choisi',
        (tester) async {
      await _pump(tester, _FakeGoal(const GoalState()), const GoalPage());

      expect(find.text('Nouvel objectif'), findsOneWidget);
      expect(_juzCells(), findsNWidgets(30));
      expect(find.text('Sélectionne au moins un juz.'), findsOneWidget);

      final button = tester
          .widget<ElevatedButton>(find.byKey(const ValueKey('goal-start')));
      expect(button.onPressed, isNull);
    });

    testWidgets('choisir des juz met à jour le récapitulatif et crée l\'objectif sur 21 jours',
        (tester) async {
      final fake = _FakeGoal(const GoalState());
      await _pump(tester, fake, const GoalPage());

      await tester.tap(find.byKey(const ValueKey('juz-1')));
      await tester.tap(find.byKey(const ValueKey('juz-3')));
      await tester.pump();

      expect(find.text('2 juz · 9 versets'), findsOneWidget);
      expect(find.textContaining('≈ 1,9 pages'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('goal-start')));
      await tester.pumpAndSettle();

      expect(fake.createdJuz, [1, 3]);
      expect(fake.createdDays, 21); // durée par défaut : 3 semaines
    });

    testWidgets('un raccourci de durée change la durée envoyée', (tester) async {
      final fake = _FakeGoal(const GoalState());
      await _pump(tester, fake, const GoalPage());

      await tester.tap(find.byKey(const ValueKey('juz-1')));
      await tester.tap(find.text('1 semaine'));
      await tester.pump();
      expect(find.text('7 jours'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('goal-start')));
      await tester.pumpAndSettle();

      expect(fake.createdJuz, [1]);
      expect(fake.createdDays, 7);
    });

    testWidgets('un objectif terminé aujourd\'hui est salué, et l\'historique listé',
        (tester) async {
      final state = GoalState(history: [
        Goal(
          id: 2,
          juz: const [12, 17, 18, 19, 20],
          startDate: '2026-06-01',
          endDate: '2026-06-21',
          status: GoalStatus.completed,
          closedDate: _today(),
        ),
        const Goal(
          id: 1,
          juz: [5],
          startDate: '2026-05-01',
          endDate: '2026-05-21',
          status: GoalStatus.expired,
          closedDate: '2026-05-22',
        ),
      ]);
      await _pump(tester, _FakeGoal(state), const GoalPage());

      expect(find.text('Objectif terminé, Alhamdulillah !'), findsOneWidget);
      expect(find.text('Juz 12, 17 à 20'), findsOneWidget); // bannière
      expect(find.text('Juz 12, 17 à 20 · 21 jours'), findsOneWidget); // historique
      expect(find.text('Non terminé (échéance le 21 mai)'), findsOneWidget);
    });
  });

  // ── Page Objectif : avec un objectif ───────────────────────────────────
  group('GoalPage avec un objectif', () {
    testWidgets('affiche l\'avancement, le rythme et l\'extrait du jour',
        (tester) async {
      await _pump(tester, _FakeGoal(_activeState()), const GoalPage());

      expect(find.text('Objectif en cours'), findsOneWidget);
      expect(find.text('Juz 1, 3'), findsOneWidget);
      expect(find.text('0 %'), findsOneWidget);
      expect(find.text('0 / 9 versets'), findsOneWidget);
      expect(find.text('Jour 1 / 3'), findsOneWidget);
      expect(find.text('3 jours restants'), findsOneWidget);
      expect(find.text('Dans le rythme'), findsOneWidget);

      expect(find.text('Extrait du jour'), findsOneWidget);
      expect(find.text('S1 1 → 3'), findsOneWidget);
      expect(find.text('0 / 3 versets lus'), findsOneWidget);
      expect(find.text('Lire l\'extrait'), findsOneWidget);

      // Le formulaire de création n'est pas affiché.
      expect(find.text('Nouvel objectif'), findsNothing);
    });

    testWidgets('extrait lu en entier : message de réussite et rythme en avance',
        (tester) async {
      final state = _activeState(read: {'1_1', '1_2', '1_3'});
      await _pump(tester, _FakeGoal(state), const GoalPage());

      expect(find.text('Extrait du jour terminé'), findsOneWidget);
      expect(find.text('3 versets lus'), findsOneWidget);
      expect(find.text('Lire la suite'), findsOneWidget);
      expect(find.text('Lire l\'extrait'), findsNothing);
      expect(find.text('33 %'), findsOneWidget);
      expect(find.text('En avance'), findsOneWidget);
    });

    testWidgets('abandonner demande confirmation avant d\'agir', (tester) async {
      final fake = _FakeGoal(_activeState());
      await _pump(tester, fake, const GoalPage());

      await tester.tap(find.text('Abandonner cet objectif'));
      await tester.pumpAndSettle();
      expect(find.text('Abandonner l\'objectif ?'), findsOneWidget);
      expect(fake.abandoned, isFalse);

      // « Annuler » ne fait rien.
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(fake.abandoned, isFalse);

      // « Abandonner » confirme.
      await tester.tap(find.text('Abandonner cet objectif'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abandonner'));
      await tester.pumpAndSettle();
      expect(fake.abandoned, isTrue);
    });
  });

  // ── Carte de l'accueil ─────────────────────────────────────────────────
  group('GoalHomeCard', () {
    Widget home() => const Scaffold(
          body: SingleChildScrollView(child: GoalHomeCard()),
        );

    testWidgets('sans objectif : invitation à en fixer un', (tester) async {
      await _pump(tester, _FakeGoal(const GoalState()), home());

      expect(find.text('Fixer un objectif'), findsOneWidget);
    });

    testWidgets('avec un objectif : extrait du jour et avancement',
        (tester) async {
      await _pump(tester, _FakeGoal(_activeState()), home());

      expect(find.text('Objectif · Juz 1, 3'), findsOneWidget);
      expect(find.text('S1 1 → 3'), findsOneWidget);
      expect(find.text('Jour 1 / 3'), findsOneWidget);
      expect(find.text('Dans le rythme'), findsOneWidget);
      expect(find.text('Fixer un objectif'), findsNothing);
    });

    testWidgets('extrait terminé : la carte le dit', (tester) async {
      final state = _activeState(read: {'1_1', '1_2', '1_3'});
      await _pump(tester, _FakeGoal(state), home());

      expect(find.text('Extrait du jour terminé'), findsOneWidget);
    });
  });
}
