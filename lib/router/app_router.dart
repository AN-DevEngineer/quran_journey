import 'package:go_router/go_router.dart';
import 'package:quran_journey/models/hizb.dart';
import 'package:quran_journey/models/juz.dart';
import 'package:quran_journey/models/surah.dart';
import 'package:quran_journey/screens/challenge/surah_order_page.dart';
import 'package:quran_journey/screens/lecture/hizb_details_page.dart';
import 'package:quran_journey/screens/lecture/hizb_list_page.dart';
import 'package:quran_journey/screens/lecture/home_page.dart';
import 'package:quran_journey/screens/lecture/juz_details_page.dart';
import 'package:quran_journey/screens/lecture/juz_list_page.dart';
import 'package:quran_journey/screens/lecture/read_page.dart';
import 'package:quran_journey/screens/lecture/surah_list_page.dart';
import 'package:quran_journey/screens/lecture/surah_read_page.dart';
import 'package:quran_journey/screens/challenge/challenge_page.dart';
import 'package:quran_journey/screens/goal/goal_page.dart';
import 'package:quran_journey/screens/goal/goal_read_page.dart';
import 'package:quran_journey/screens/stats/stats_page.dart';
import 'package:quran_journey/screens/about/about_page.dart';
import 'package:quran_journey/screens/main_shell.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: '/lecture',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) => MainShell(child: navigationShell),
      branches: [
        StatefulShellBranch(routes: [
          GoRoute(
            path: '/lecture',
            name: 'lecture',
            builder: (context, state) => const HomePage(),
            routes: [
              GoRoute(path: 'read', name: 'read', builder: (context, state) => const ReadPage()),
              GoRoute(path: 'surahs', name: 'surahs', builder: (context, state) => const SurahListPage()),
              GoRoute(
                path: 'surah', name: 'surahRead',
                builder: (context, state) {
                  final extra = state.extra as Map<String, dynamic>;
                  return SurahReadPage(
                    surah: extra['surah'] as Surah,
                    scrollToVerse: extra['scrollToVerse'] as int?,
                    fromChallenge: extra['fromChallenge'] as bool? ?? false,
                    challengeStart: extra['challengeStart'] as int?,
                    challengeEnd: extra['challengeEnd'] as int?,
                  );
                },
              ),
              GoRoute(path: 'juz', name: 'juzList', builder: (context, state) => const JuzListPage()),
              GoRoute(
                path: 'juz/details', name: 'juzDetails',
                builder: (context, state) {
                  final extra = state.extra as Map<String, dynamic>;
                  return JuzDetailsPage(juz: extra['juz'] as Juz, surahs: extra['surahs'] as List<Surah>);
                },
              ),
              GoRoute(path: 'hizb', name: 'hizbList', builder: (context, state) => const HizbListPage()),
              GoRoute(
                path: 'hizb/details', name: 'hizbDetails',
                builder: (context, state) {
                  final extra = state.extra as Map<String, dynamic>;
                  return HizbDetailsPage(hizb: extra['hizb'] as Hizb, surahs: extra['surahs'] as List<Surah>);
                },
              ),
            ],
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/challenges', name: 'challenges', builder: (context, state) => const ChallengePage()),
          GoRoute(
            path: '/challenges/order',
            name: 'challenge_order',
            builder: (context, state) => const SurahOrderPage(),
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: '/goal',
            name: 'goal',
            builder: (context, state) => const GoalPage(),
            routes: [
              GoRoute(
                path: 'read',
                name: 'goalRead',
                builder: (context, state) => const GoalReadPage(),
              ),
            ],
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/stats', name: 'stats', builder: (context, state) => const StatsPage()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/about', name: 'about', builder: (context, state) => const AboutPage()),
        ]),
      ],
    ),
  ],
);
