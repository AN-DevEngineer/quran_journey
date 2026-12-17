import 'package:flutter_test/flutter_test.dart';
import 'package:quran_journey/models/goal.dart';

void main() {
  group('Goal', () {
    test('les juz sont enregistrés triés et sans doublon', () {
      expect(Goal.encodeJuz([20, 12, 17, 18, 19, 12]), '12,17,18,19,20');
    });

    test('lecture des juz enregistrés', () {
      expect(Goal.decodeJuz('12,17,18,19,20'), [12, 17, 18, 19, 20]);
      expect(Goal.decodeJuz(''), isEmpty);
    });

    test('aller-retour avec la base', () {
      const goal = Goal(
        id: 7,
        juz: [12, 17, 18, 19, 20],
        startDate: '2026-06-01',
        endDate: '2026-06-21',
        status: GoalStatus.completed,
        closedDate: '2026-06-15',
      );
      final map = {'id': 7, ...goal.toMap()};
      final back = Goal.fromMap(map);

      expect(back.id, 7);
      expect(back.juz, [12, 17, 18, 19, 20]);
      expect(back.startDate, '2026-06-01');
      expect(back.endDate, '2026-06-21');
      expect(back.status, GoalStatus.completed);
      expect(back.closedDate, '2026-06-15');
    });

    test('un nouvel objectif est actif et sans date de clôture', () {
      const goal = Goal(
          juz: [1], startDate: '2026-06-01', endDate: '2026-06-03');
      expect(goal.isActive, isTrue);
      expect(goal.closedDate, isNull);
      expect(goal.toMap()['status'], 'active');
    });
  });
}
