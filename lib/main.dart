import 'dart:io';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_journey/database/database_helper.dart';
import 'package:quran_journey/router/app_router.dart';
import 'package:quran_journey/theme/app_theme.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:quran_journey/providers/settings_provider.dart';
import 'package:quran_journey/utils/notification_service.dart';
import 'package:quran_journey/utils/notification_worker.dart';
import 'package:quran_journey/widgets/resume_observer.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isLinux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));

  await DatabaseHelper.instance.database;
  final prefs = await SharedPreferences.getInstance();

  if (Platform.isAndroid) {
    final notifService = NotificationService();
    await notifService.init();

    const welcomeKey = 'welcome_notification_sent';
    final welcomeSent = prefs.getBool(welcomeKey) ?? false;
    if (!welcomeSent) {
      await notifService.sendWelcomeNotification();
      await prefs.setBool(welcomeKey, true);
    }

    // Plus d'appel à scheduleAll() – les notifications fixes sont gérées par WorkManager
    await Workmanager().initialize(workmanagerCallback);
    await Workmanager().registerPeriodicTask(
      'quran_conditional_notifs', 'checkAndNotify',
      frequency: const Duration(minutes: 20),
      constraints: Constraints(
        networkType: NetworkType.notRequired,
        requiresBatteryNotLow: false,
        requiresCharging: false,
        requiresDeviceIdle: false,
      ),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.replace,
    );
    // print('🔁 [Main] WorkManager enregistré avec succès');
  }

  runApp(ProviderScope(
    overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    child: const QuranJourneyApp(),
  ));
}

class QuranJourneyApp extends ConsumerStatefulWidget {
  const QuranJourneyApp({super.key});

  @override
  ConsumerState<QuranJourneyApp> createState() => _QuranJourneyAppState();
}

class _QuranJourneyAppState extends ConsumerState<QuranJourneyApp> {
  @override
  void initState() {
    super.initState();
    // Une seule fois au démarrage (et non plus à chaque construction de l'app).
    // La validité du streak est vérifiée au chargement de la progression.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final prefs = ref.read(sharedPrefsProvider);
      ref.read(settingsProvider.notifier).init(prefs);
      ref.read(progressProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    // ResumeObserver rafraîchit ce qui dépend du jour et de l'heure quand l'app
    // revient au premier plan.
    return ResumeObserver(
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        title: 'QuranJourney',
        theme: AppTheme.theme,
        routerConfig: appRouter,
      ),
    );
  }
}