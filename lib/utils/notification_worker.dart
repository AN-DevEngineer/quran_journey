import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:quran_journey/database/repositories/app_state_repository.dart';
import 'package:quran_journey/database/repositories/goal_repository.dart';
import 'package:quran_journey/database/repositories/goal_verse_read_repository.dart';
import 'package:quran_journey/utils/challenge_service.dart';
import 'package:quran_journey/utils/goal_notification_planner.dart';
import 'package:quran_journey/utils/goal_planner.dart';
import 'package:workmanager/workmanager.dart';

@pragma('vm:entry-point')
void workmanagerCallback() {
  Workmanager().executeTask((taskName, inputData) async {
    final appState = AppStateRepository();
    final notif = FlutterLocalNotificationsPlugin();
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');

    await notif.initialize(
      settings: const InitializationSettings(android: android),
    );

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'quran_journey_channel',
        'QuranJourney',
        channelDescription: 'Rappels de lecture du Coran',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      ),
    );

    final today = DateTime.now().toIso8601String().substring(0, 10);

    Future<bool> shouldSend(String key) async {
      final k = '${key}_sent_$today';
      final already = await appState.get(k);
      if (already == null) {
        await appState.set(k, '1');
        return true;
      }
      return false;
    }

    final hour = DateTime.now().hour;
    final minute = DateTime.now().minute;
    final weekday = DateTime.now().weekday;

    final streak = await appState.getInt('streak');
    final todayVerses = await appState.getInt('day_$today');

    final activeCh = await appState.getInt('ch_active');
    final challengeService = ChallengeService();
    final chDone = await challengeService.isTodayChallengeCompleted();

    // ─── Paliers streak ────────────────────────────────────────────────
    for (final days in [7, 15, 30, 90, 180, 365]) {
      final already = await appState.get('streak_milestone_$days');
      if (already == null && streak >= days) {
        await appState.set('streak_milestone_$days', '1');
        await notif.show(
          id: 2000 + days,
          title: '🔥 Constance récompensée',
          body: 'MashAllah ! Cela fait $days jours que vous revenez au Coran.',
          notificationDetails: details,
        );
        break;
      }
    }

    // ─── Rappels conditionnels ─────────────────────────────────────────
    if (hour == 10 && todayVerses == 0 && await shouldSend('notif_10')) {
      await notif.show(
        id: 10,
        title: '📖 Avez-vous lu aujourd\'hui ?',
        body: 'Quelques versets suffisent.',
        notificationDetails: details,
      );
    }
    if (hour == 15 && todayVerses == 0 && await shouldSend('notif_15')) {
      await notif.show(
        id: 11,
        title: '📖 Une pause avec le Coran ?',
        body: 'Quelques versets peuvent illuminer votre après-midi.',
        notificationDetails: details,
      );
    }
    if (hour == 20 && todayVerses == 0 && await shouldSend('notif_20')) {
      await notif.show(
        id: 12,
        title: '📖 Un moment de lecture ce soir ?',
        body: 'Quelques versets avant la fin de la journée.',
        notificationDetails: details,
      );
    }
    if (hour == 23 && todayVerses == 0 && await shouldSend('notif_23')) {
      await notif.show(
        id: 23,
        title: '🌙 Une pensée pour le Coran',
        body: 'Un verset avant de dormir ?',
        notificationDetails: details,
      );
    }
    if (hour == 21 &&
        streak > 0 &&
        todayVerses == 0 &&
        await shouldSend('notif_21')) {
      await notif.show(
        id: 20,
        title: '🔥 $streak jours de constance',
        body: 'Quelques versets aujourd\'hui pour poursuivre votre élan.',
        notificationDetails: details,
      );
    }

    // 14h — Rappel de challenge
    if (hour == 14 && !chDone && await shouldSend('notif_14')) {
      if (activeCh > 0) {
        await notif.show(
          id: 30,
          title: '🎯 Ton challenge t\'attend',
          body: 'Ouvrez QuranJourney pour relever votre challenge du jour.',
          notificationDetails: details,
        );
      } else {
        await notif.show(
          id: 31,
          title: '🎯 Aucun challenge en cours',
          body: 'Ouvrez QuranJourney pour lancer votre challenge du jour.',
          notificationDetails: details,
        );
      }
    }

    // ─── Al-Kahf vendredi matin ────────────────────────────────────────
    final now = DateTime.now();
    if (now.weekday == 5 && hour == 8) {
      final ts = await appState.get('surah_completed_timestamp_18');
      bool alreadyRead = false;
      if (ts != null) {
        final completedAt = DateTime.fromMillisecondsSinceEpoch(int.parse(ts));
        final periodStart = DateTime(now.year, now.month, now.day - 1, 20);
        final periodEnd = DateTime(now.year, now.month, now.day, 20);
        alreadyRead = completedAt.isAfter(periodStart) &&
            completedAt.isBefore(periodEnd);
      }
      if (!alreadyRead && await shouldSend('notif_kahf_friday')) {
        await notif.show(
          id: 2007,
          title: '📖 Al-Kahf — Vendredi',
          body: 'N\'oubliez pas Al-Kahf aujourd\'hui. Baraka du vendredi.',
          notificationDetails: details,
        );
      }
    }

    // ─── Notifications fixes ───────────────────────────────────────────
    // Ya-Sin à 5h30
    if (hour == 5 && minute >= 30 && await shouldSend('fixed_yasin')) {
      await notif.show(
        id: 1,
        title: '🌅 Ya-Sin — Lecture du matin',
        body: 'Commencez votre journée avec la récitation de Ya-Sin.',
        notificationDetails: details,
      );
    }
    // Al-Kahf nuit du vendredi (jeudi 20h)
    if (weekday == 4 &&
        hour == 20 &&
        minute >= 0 &&
        await shouldSend('fixed_kahf_night')) {
      await notif.show(
        id: 2,
        title: '🌙 Al-Kahf — Nuit du vendredi',
        body: 'La nuit du vendredi commence. C\'est l\'heure d\'Al-Kahf.',
        notificationDetails: details,
      );
    }
    // Sourates recommandées pour la nuit à 21h30
    if (hour == 21 && minute >= 30 && await shouldSend('fixed_night_suras')) {
      await notif.show(
        id: 7,
        title: '🌙 Sourates recommandées pour la nuit',
        body:
            'Lisez Al-Mulk, As-Sajda et Al-Waqi\'a avant de dormir. Baraka sur votre nuit.',
        notificationDetails: details,
      );
    }

    // ─── Notification de challenge à 8h ────────────────────────────────
    const autoLaunchHour = 8;
    if (hour >= autoLaunchHour && await shouldSend('notif_challenge_8h')) {
      final todayCount = await appState.getInt('ch_count_$today');
      if (todayCount < 5) {
        await notif.show(
          id: 2008,
          title: '📖 Ton challenge du jour est prêt !',
          body: 'Ouvre QuranJourney pour découvrir ton challenge.',
          notificationDetails: details,
        );
      }
    }

    // ─── Objectif : rappel du matin (dès 7h) et de fin d'après-midi (dès 17h) ──
    // Le worker ne charge pas le Coran : il lit la base et app_state. L'app y
    // laisse « où reprendre » (goal_resume_label) et la date du jour où
    // l'extrait a été terminé (goal_extract_done_date).
    // Un souci côté objectifs ne doit jamais empêcher les autres rappels.
    try {
      final goal = await GoalRepository().getActiveGoal();
      if (goal != null) {
        final decision = GoalNotificationPlanner.decide(
          now: DateTime.now(),
          daysLeft: GoalPlanner.daysLeft(today, goal.endDate),
          resumeLabel: await appState.get('goal_resume_label'),
          extractDoneToday:
              await appState.get('goal_extract_done_date') == today,
          goalReadsToday:
              await GoalVerseReadRepository().countReadOnDate(goal.id!, today),
          morningSent: await appState
                  .get('${GoalNotificationPlanner.morningKey}_sent_$today') !=
              null,
          eveningSent: await appState
                  .get('${GoalNotificationPlanner.eveningKey}_sent_$today') !=
              null,
        );
        if (decision != null && await shouldSend(decision.sentKey)) {
          await notif.show(
            id: decision.id,
            title: decision.title,
            body: decision.body,
            notificationDetails: details,
          );
        }
      }
    } catch (_) {}

    return Future.value(true);
  });
}