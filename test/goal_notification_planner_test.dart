import 'package:flutter_test/flutter_test.dart';
import 'package:quran_journey/utils/goal_notification_planner.dart';
import 'package:quran_journey/utils/notification_worker.dart';

// Un jeudi quelconque ; seule l'heure compte pour la décision.
DateTime _at(int hour, [int minute = 0]) => DateTime(2026, 12, 17, hour, minute);

GoalNotification? _decide({
  required DateTime now,
  int daysLeft = 14,
  String? resumeLabel = 'An-Nur 1',
  bool extractDoneToday = false,
  int goalReadsToday = 0,
  bool morningSent = false,
  bool eveningSent = false,
}) =>
    GoalNotificationPlanner.decide(
      now: now,
      daysLeft: daysLeft,
      resumeLabel: resumeLabel,
      extractDoneToday: extractDoneToday,
      goalReadsToday: goalReadsToday,
      morningSent: morningSent,
      eveningSent: eveningSent,
    );

void main() {
  group('rappel du matin (dès 7h)', () {
    test('rien avant 7h', () {
      expect(_decide(now: _at(0)), isNull);
      expect(_decide(now: _at(5, 30)), isNull);
      expect(_decide(now: _at(6, 59)), isNull);
    });

    test('part dès 7h00 avec l\'endroit où reprendre et les jours restants', () {
      final n = _decide(now: _at(7))!;
      expect(n.id, 3001);
      expect(n.sentKey, 'goal_am');
      expect(n.title, contains('t\'attend'));
      expect(n.body, 'Reprends à An-Nur 1 · 14 jours restants');
    });

    test('toujours possible en milieu de journée, jusqu\'à 16h59', () {
      expect(_decide(now: _at(12))!.id, 3001);
      expect(_decide(now: _at(16, 59))!.id, 3001);
    });

    test('une seule fois par jour', () {
      expect(_decide(now: _at(8), morningSent: true), isNull);
      expect(_decide(now: _at(14), morningSent: true), isNull);
    });

    test('pas de rappel si l\'extrait du jour est déjà terminé', () {
      expect(_decide(now: _at(9), extractDoneToday: true), isNull);
    });

    test('envoyé même si une partie de l\'extrait est déjà lue', () {
      expect(_decide(now: _at(9), goalReadsToday: 5)!.id, 3001);
    });
  });

  group('rappel de fin d\'après-midi (dès 17h)', () {
    test('part dès 17h00 si rien n\'a été coché aujourd\'hui', () {
      final n = _decide(now: _at(17), morningSent: true)!;
      expect(n.id, 3002);
      expect(n.sentKey, 'goal_pm');
      expect(n.title, contains('pas encore lu'));
      expect(n.body, 'Reprends à An-Nur 1 · 14 jours restants');
    });

    test('pas de rappel si au moins un verset de l\'extrait a été coché', () {
      expect(_decide(now: _at(18), goalReadsToday: 1), isNull);
    });

    test('une seule fois par jour', () {
      expect(_decide(now: _at(19), eveningSent: true), isNull);
    });

    test('jusqu\'à la fin de la journée', () {
      expect(_decide(now: _at(23, 40))!.id, 3002);
    });

    test('téléphone réveillé tard : seul le rappel du soir part, jamais les deux', () {
      // Le matin n'a jamais été envoyé, mais il est 18h.
      final n = _decide(now: _at(18))!;
      expect(n.id, 3002);
      // Et si tu as déjà lu, le rappel du matin ne part pas à sa place.
      expect(_decide(now: _at(18), goalReadsToday: 3), isNull);
    });

    test('tout lu aujourd\'hui : pas de rappel du soir', () {
      expect(_decide(now: _at(18), extractDoneToday: true, goalReadsToday: 4),
          isNull);
    });
  });

  group('textes', () {
    test('dernier jour', () {
      final n = _decide(now: _at(8), daysLeft: 1)!;
      expect(n.body, 'Reprends à An-Nur 1 · Dernier jour');
    });

    test('sans endroit connu où reprendre : seulement les jours restants', () {
      final n = _decide(now: _at(8), resumeLabel: null)!;
      expect(n.body, '14 jours restants');
      expect(_decide(now: _at(8), resumeLabel: '')!.body, '14 jours restants');
    });
  });

  group('cas sans objectif utile', () {
    test('objectif échu (0 jour restant) : aucun rappel', () {
      expect(_decide(now: _at(8), daysLeft: 0), isNull);
      expect(_decide(now: _at(18), daysLeft: 0), isNull);
    });
  });

  // Les tests ne chargent pas notification_worker.dart tout seuls ; cette
  // référence force sa compilation, pour qu'une erreur dans le worker soit
  // détectée par `flutter test` et pas seulement au lancement de l'app.
  test('le worker des notifications se compile', () {
    expect(workmanagerCallback, isA<Function>());
  });
}
