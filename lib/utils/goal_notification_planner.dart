// goal_notification_planner.dart
//
// Décide, en logique pure, quelle notification d'objectif envoyer (s'il y en a
// une). Le worker (notification_worker.dart) rassemble les informations, appelle
// [GoalNotificationPlanner.decide], puis affiche la notification retournée.
//
// Deux rappels par jour au maximum :
//  - le matin : au premier passage à partir de 7h, tant que l'extrait du jour
//    n'est pas terminé ;
//  - en fin d'après-midi : au premier passage à partir de 17h, seulement si
//    aucun verset de l'extrait n'a été coché aujourd'hui.
//
// Le matin ne se déclenche qu'avant 17h : si le téléphone se réveille tard,
// on n'envoie pas les deux rappels d'un coup.

import 'package:quran_journey/utils/goal_format.dart';

class GoalNotification {
  final int id;
  final String title;
  final String body;

  /// Clé à passer à `shouldSend` pour ne l'envoyer qu'une fois par jour.
  /// info • Angle brackets will be interpreted as HTML. Try using backticks around the content with angle brackets, or
         /// try replacing `<` with `&lt;` and `>` with `&gt;` • lib/utils/goal_notification_planner.dart:24:41 •
         /// unintended_html_in_doc_comment
  /// Le marqueur est enregistré sous « &lt;sentKey&gt;_sent_AAAA-MM-JJ ».
  final String sentKey;

  const GoalNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.sentKey,
  });
}

class GoalNotificationPlanner {
  GoalNotificationPlanner._();

  /// Heure à partir de laquelle le rappel du matin peut partir.
  static const int morningHour = 7;

  /// Heure à partir de laquelle le rappel de fin d'après-midi peut partir
  /// (et à laquelle celui du matin n'est plus envoyé).
  static const int eveningHour = 17;

  static const int morningId = 3001;
  static const int eveningId = 3002;

  static const String morningKey = 'goal_am';
  static const String eveningKey = 'goal_pm';

  /// Retourne la notification à envoyer maintenant, ou null.
  ///
  /// - [daysLeft] : jours restants, aujourd'hui compris (0 = objectif échu).
  /// - [resumeLabel] : où reprendre (« An-Nur 1 »), ou null si inconnu.
  /// - [extractDoneToday] : l'extrait du jour est entièrement lu.
  /// - [goalReadsToday] : versets cochés aujourd'hui dans l'objectif.
  /// - [morningSent] / [eveningSent] : rappel déjà envoyé aujourd'hui.
  static GoalNotification? decide({
    required DateTime now,
    required int daysLeft,
    required String? resumeLabel,
    required bool extractDoneToday,
    required int goalReadsToday,
    required bool morningSent,
    required bool eveningSent,
  }) {
    if (daysLeft <= 0) return null;

    final where = resumeLabel == null || resumeLabel.isEmpty
        ? ''
        : 'Reprends à $resumeLabel · ';
    final body = '$where${GoalFormat.daysLeftLabel(daysLeft)}';

    if (now.hour >= eveningHour) {
      if (eveningSent || goalReadsToday > 0) return null;
      return GoalNotification(
        id: eveningId,
        title: '🚩 Ton extrait du jour n\'est pas encore lu',
        body: body,
        sentKey: eveningKey,
      );
    }

    if (now.hour >= morningHour) {
      if (morningSent || extractDoneToday) return null;
      return GoalNotification(
        id: morningId,
        title: '🚩 Ton extrait du jour t\'attend',
        body: body,
        sentKey: morningKey,
      );
    }

    return null;
  }
}
