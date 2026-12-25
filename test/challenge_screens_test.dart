import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_journey/database/repositories/app_state_repository.dart';
import 'package:quran_journey/database/repositories/reading_log_repository.dart';
import 'package:quran_journey/models/daily_aggregate.dart';
import 'package:quran_journey/models/surah.dart';
import 'package:quran_journey/providers/challenge_provider.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:quran_journey/providers/quran_provider.dart';
import 'package:quran_journey/providers/surah_order_provider.dart';
import 'package:quran_journey/screens/challenge/challenge_page.dart';
import 'package:quran_journey/screens/challenge/surah_order_page.dart';
import 'package:quran_journey/utils/challenge_catalog.dart';
import 'package:quran_journey/utils/challenge_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Les écrans des challenges (providers simulés), puis le chargement réel de la
// page d'ordre sur une base SQLite temporaire (jamais ta vraie base).

class _FakeQuran extends QuranNotifier {
  final List<Surah> data;
  _FakeQuran(this.data);

  @override
  Future<List<Surah>> build() async => data;
}

class _FakeProgress extends ProgressNotifier {
  final ProgressState initial;
  _FakeProgress(this.initial);

  @override
  Future<ProgressState> build() async => initial;
}

class _FakeChallenge extends ChallengeNotifier {
  final ChallengeState initial;
  int created = 0;
  _FakeChallenge(this.initial);

  @override
  Future<ChallengeState> build() async => initial;

  @override
  Future<void> createChallenge() async {
    created++;
  }
}

Surah _surah(int number, String name, int verses) => Surah.fromJson({
      'surah': number,
      'name': name,
      'verses': [
        for (var v = 1; v <= verses; v++)
          {'verse': v, 'text': 'v', 'total_chars': 10},
      ],
    }, {});

String _day(int daysAgo) => DateTime.now()
    .subtract(Duration(days: daysAgo))
    .toIso8601String()
    .substring(0, 10);

/// Affiche la page des challenges avec l'état voulu.
Future<_FakeChallenge> _pumpPage(
  WidgetTester tester,
  ChallengeState state, {
  ProgressState progress = const ProgressState(),
}) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final fake = _FakeChallenge(state);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      challengeProvider.overrideWith(() => fake),
      progressProvider.overrideWith(() => _FakeProgress(progress)),
      quranProvider
          .overrideWith(() => _FakeQuran([_surah(108, 'Al-Kawthar', 3)])),
    ],
    child: const MaterialApp(home: ChallengePage()),
  ));
  await tester.pumpAndSettle();
  return fake;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ── Page des challenges ────────────────────────────────────────────────
  group('page des challenges', () {
    testWidgets('pas de challenge actif : la carte propose d\'en lancer un',
        (tester) async {
      final fake = await _pumpPage(tester, const ChallengeState());

      expect(find.text('Prêt pour un challenge ?'), findsOneWidget);
      expect(find.text('On commence par les sourates courtes.'), findsOneWidget);

      await tester.tap(find.text('Lancer un challenge'));
      await tester.pumpAndSettle();
      expect(fake.created, 1);
    });

    testWidgets('avec des lectures récentes : texte sur la lecture des 7 jours',
        (tester) async {
      await _pumpPage(
        tester,
        const ChallengeState(),
        progress: ProgressState(
            last7Days: [DailyAggregate(date: _day(1), versesRead: 40)]),
      );

      expect(find.text('Calibré sur votre lecture des 7 derniers jours.'),
          findsOneWidget);
    });

    testWidgets('la lecture d\'aujourd\'hui seule ne compte pas', (tester) async {
      await _pumpPage(
        tester,
        const ChallengeState(),
        progress: ProgressState(
            last7Days: [DailyAggregate(date: _day(0), versesRead: 40)]),
      );

      expect(find.text('On commence par les sourates courtes.'), findsOneWidget);
    });

    testWidgets('journée terminée par le budget, avant 5 challenges',
        (tester) async {
      await _pumpPage(
        tester,
        const ChallengeState(
            todayCount: 2, todayCompleted: 2, canCreate: false),
      );

      expect(find.text('Les challenges du jour sont terminés'), findsOneWidget);
      expect(find.text('Aujourd\'hui : 2 (journée terminée)'), findsOneWidget);
      expect(find.text('Lancer un challenge'), findsNothing);
      expect(find.text('5 challenges accomplis !'), findsNothing);
    });

    testWidgets('5 challenges accomplis', (tester) async {
      await _pumpPage(
        tester,
        const ChallengeState(
            todayCount: 5, todayCompleted: 5, canCreate: false),
      );

      expect(find.text('5 challenges accomplis !'), findsOneWidget);
      expect(find.text('Aujourd\'hui : 5 / 5'), findsOneWidget);
    });

    testWidgets('affiche le nombre de sourates proposées', (tester) async {
      await _pumpPage(tester, const ChallengeState(proposedCount: 12));

      expect(find.text('Sourates proposées'), findsOneWidget);
      expect(find.text('12 / 114'), findsOneWidget);
    });

    testWidgets('un challenge actif remplace la carte de création',
        (tester) async {
      await _pumpPage(
        tester,
        const ChallengeState(
          activeChallenge: ActiveChallenge(
            blockId: 1,
            surahNumber: 108,
            surahName: 'Al-Kawthar',
            totalVerses: 3,
            partStart: 1,
            partEnd: 3,
          ),
          todayCount: 1,
        ),
      );

      expect(find.textContaining('Al-Kawthar'), findsWidgets);
      expect(find.text('Lancer un challenge'), findsNothing);
      expect(find.text('Aujourd\'hui : 0 / 5'), findsOneWidget);
    });
  });

  // ── Page d'ordre ───────────────────────────────────────────────────────
  group('page d\'ordre des sourates', () {
    testWidgets('versets proposés, sourate terminée et sourate à venir',
        (tester) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(ProviderScope(
        overrides: [
          surahOrderProvider.overrideWith((ref) async => const [
                SurahOrderItem(
                    surah: 108,
                    name: 'Al-Kawthar',
                    proposed: true,
                    done: true,
                    coveredVerses: 3,
                    totalVerses: 3),
                SurahOrderItem(
                    surah: 2,
                    name: 'Al-Baqarah',
                    proposed: true,
                    done: false,
                    coveredVerses: 8,
                    totalVerses: 286),
                SurahOrderItem(
                    surah: 67,
                    name: 'Al-Mulk',
                    proposed: false,
                    done: false,
                    coveredVerses: 0,
                    totalVerses: 30),
              ]),
        ],
        child: const MaterialApp(home: SurahOrderPage()),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Al-Kawthar'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      expect(find.text('8 / 286 versets'), findsOneWidget);
      expect(find.text('À venir'), findsOneWidget);
    });
  });

  // ── Chargement réel de la page d'ordre ─────────────────────────────────
  group('surahOrderProvider', () {
    late Directory tempDir;
    late List<Surah> quran;

    setUpAll(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      tempDir = await Directory.systemTemp.createTemp('quran_journey_test_');
      await databaseFactoryFfi.setDatabasesPath(tempDir.path);
      final data = json.decode(
          await rootBundle.loadString('assets/data/quran.json')) as List;
      quran = [
        for (final s in data) Surah.fromJson(s as Map<String, dynamic>, {}),
      ];
    });

    tearDownAll(() async {
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    });

    test('reflète les challenges proposés, dans l\'ordre de proposition',
        () async {
      final service = ChallengeService();
      await service.resetAll();
      await AppStateRepository().resetAll();
      await ReadingLogRepository().resetAll();
      await service.createChallenge(
          catalog: ChallengeCatalog.fromSurahs(quran)); // Al-Kawthar

      final container = ProviderContainer(
        overrides: [quranProvider.overrideWith(() => _FakeQuran(quran))],
      );
      addTearDown(container.dispose);
      container.listen(surahOrderProvider, (previous, next) {});
      final items = await container.read(surahOrderProvider.future);

      expect(items.length, 114);
      expect(items.first.surah, 108);
      expect(items.first.proposed, isTrue);
      expect(items.first.coveredVerses, 3);
      expect(items.first.totalVerses, 3);
      expect(items.first.done, isFalse);
      expect(items[1].proposed, isFalse);
    });
  });
}
