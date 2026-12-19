import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_journey/main.dart' show QuranJourneyApp;
import 'package:quran_journey/providers/challenge_provider.dart';
import 'package:quran_journey/providers/clock_provider.dart';
import 'package:quran_journey/providers/daily_verse_provider.dart';
import 'package:quran_journey/providers/goal_provider.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:quran_journey/providers/resume_refresh_provider.dart';
import 'package:quran_journey/providers/suggestions_provider.dart';
import 'package:quran_journey/widgets/resume_observer.dart';

// Rafraîchissement au retour dans l'app. Les providers sont remplacés par de
// faux qui comptent combien de fois ils sont recalculés ; l'horloge est
// simulée pour changer de jour sans attendre minuit.

class _FakeProgress extends ProgressNotifier {
  int refreshes = 0;

  @override
  Future<ProgressState> build() async => const ProgressState();

  @override
  Future<void> refresh() async {
    refreshes++;
  }
}

class _FakeGoal extends GoalNotifier {
  int builds = 0;

  @override
  Future<GoalState> build() async {
    builds++;
    return const GoalState();
  }
}

class _FakeChallenge extends ChallengeNotifier {
  int builds = 0;

  @override
  Future<ChallengeState> build() async {
    builds++;
    return const ChallengeState();
  }
}

class _FakeRefresher implements ResumeRefresher {
  int calls = 0;

  @override
  Future<void> onResume() async {
    calls++;
  }
}

void main() {
  // ── Le rafraîchisseur ──────────────────────────────────────────────────
  group('ResumeRefresher', () {
    late DateTime now;
    late _FakeProgress progress;
    late _FakeGoal goal;
    late _FakeChallenge challenge;
    late int suggestionBuilds;
    late int dailyVerseBuilds;

    /// Un conteneur dont tous les providers concernés ont déjà été calculés une
    /// fois ; le rafraîchisseur est créé à la date de [now] (le « lancement »).
    Future<ProviderContainer> start(DateTime launch) async {
      now = launch;
      progress = _FakeProgress();
      goal = _FakeGoal();
      challenge = _FakeChallenge();
      suggestionBuilds = 0;
      dailyVerseBuilds = 0;

      final container = ProviderContainer(overrides: [
        clockProvider.overrideWithValue(() => now),
        progressProvider.overrideWith(() => progress),
        goalProvider.overrideWith(() => goal),
        challengeProvider.overrideWith(() => challenge),
        suggestionsProvider.overrideWith((ref) async {
          suggestionBuilds++;
          return <SuggestionWithStatus>[];
        }),
        dailyVerseProvider.overrideWith((ref) {
          dailyVerseBuilds++;
          return null;
        }),
      ]);
      addTearDown(container.dispose);

      container.read(resumeRefresherProvider); // mémorise le jour du lancement
      await container.read(goalProvider.future);
      await container.read(challengeProvider.future);
      await container.read(suggestionsProvider.future);
      container.read(dailyVerseProvider);
      return container;
    }

    /// Relit les providers pour provoquer les recalculs en attente.
    Future<void> settle(ProviderContainer c) async {
      await c.read(goalProvider.future);
      await c.read(challengeProvider.future);
      await c.read(suggestionsProvider.future);
      c.read(dailyVerseProvider);
    }

    test('même jour : seuls les suggestions et le challenge sont recalculés',
        () async {
      final c = await start(DateTime(2026, 12, 17, 8, 0));

      now = DateTime(2026, 12, 17, 21, 30); // même jour, plus tard
      await c.read(resumeRefresherProvider).onResume();
      await settle(c);

      expect(suggestionBuilds, 2); // calcul initial + recalcul
      expect(challenge.builds, 2);
      expect(goal.builds, 1);
      expect(dailyVerseBuilds, 1);
      expect(progress.refreshes, 0);
    });

    test('nouveau jour : tout est recalculé', () async {
      final c = await start(DateTime(2026, 12, 17, 23, 0));

      now = DateTime(2026, 12, 18, 7, 30); // le lendemain matin
      await c.read(resumeRefresherProvider).onResume();
      await settle(c);

      expect(suggestionBuilds, 2);
      expect(challenge.builds, 2);
      expect(goal.builds, 2);
      expect(dailyVerseBuilds, 2);
      expect(progress.refreshes, 1);
    });

    test('un changement de jour n\'est traité qu\'une fois', () async {
      final c = await start(DateTime(2026, 12, 17, 23, 0));

      now = DateTime(2026, 12, 18, 7, 30);
      await c.read(resumeRefresherProvider).onResume();
      await settle(c);

      now = DateTime(2026, 12, 18, 12, 0); // retour dans la même journée
      await c.read(resumeRefresherProvider).onResume();
      await settle(c);

      expect(progress.refreshes, 1); // pas deux fois
      expect(goal.builds, 2);
      expect(challenge.builds, 3); // recalculé à chaque retour
    });

    test('plusieurs jours sans ouvrir l\'app : un seul rafraîchissement complet',
        () async {
      final c = await start(DateTime(2026, 12, 17, 10, 0));

      now = DateTime(2026, 12, 21, 9, 0);
      await c.read(resumeRefresherProvider).onResume();
      await settle(c);

      expect(progress.refreshes, 1);
      expect(goal.builds, 2);
    });

    test('le jour de référence est celui du lancement', () async {
      // Lancée tard le soir : le retour le lendemain matin est un nouveau jour.
      final c = await start(DateTime(2026, 12, 17, 23, 59));
      now = DateTime(2026, 12, 18, 0, 5);
      await c.read(resumeRefresherProvider).onResume();

      expect(progress.refreshes, 1);
    });
  });

  // ── L'observateur de cycle de vie ──────────────────────────────────────
  group('ResumeObserver', () {
    Future<_FakeRefresher> pumpObserver(WidgetTester tester) async {
      final fake = _FakeRefresher();
      await tester.pumpWidget(ProviderScope(
        overrides: [resumeRefresherProvider.overrideWithValue(fake)],
        child: const ResumeObserver(child: SizedBox()),
      ));
      return fake;
    }

    testWidgets('déclenche le rafraîchissement au retour au premier plan',
        (tester) async {
      final fake = await pumpObserver(tester);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      expect(fake.calls, 0); // la mise en arrière-plan ne fait rien

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(fake.calls, 1);
    });

    testWidgets('chaque retour au premier plan est pris en compte',
        (tester) async {
      final fake = await pumpObserver(tester);

      for (var i = 0; i < 3; i++) {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        tester.binding
            .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      }
      expect(fake.calls, 3);
    });
  });

  // ── Création automatique du challenge ──────────────────────────────────
  group('shouldScheduleAutoChallenge', () {
    test('rien avant 8h', () {
      expect(shouldScheduleAutoChallenge(DateTime(2026, 12, 17, 7, 59), null),
          isFalse);
    });

    test('possible dès 8h si rien n\'a été programmé ce jour', () {
      expect(shouldScheduleAutoChallenge(DateTime(2026, 12, 17, 8, 0), null),
          isTrue);
      expect(
          shouldScheduleAutoChallenge(DateTime(2026, 12, 17, 15, 0), '2026-12-16'),
          isTrue);
    });

    test('une seule programmation par jour', () {
      expect(
          shouldScheduleAutoChallenge(DateTime(2026, 12, 17, 9, 0), '2026-12-17'),
          isFalse);
    });

    test('réarmée le lendemain', () {
      expect(
          shouldScheduleAutoChallenge(DateTime(2026, 12, 18, 9, 0), '2026-12-17'),
          isTrue);
    });
  });

  // main.dart n'est importé par aucun autre test : cette référence force sa
  // compilation, pour qu'une erreur y soit détectée par `flutter test`.
  test('l\'application se compile', () {
    expect(const QuranJourneyApp(), isA<Widget>());
  });
}
