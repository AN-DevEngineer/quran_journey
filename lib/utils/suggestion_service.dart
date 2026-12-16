import 'package:quran_journey/database/repositories/app_state_repository.dart';

class SurahSuggestion {
  static final _repo = AppStateRepository();

  static Future<int?> _getCompletedTimestamp(int n) async {
    final v = await _repo.get('surah_completed_timestamp_$n');
    return v != null ? int.tryParse(v) : null;
  }

  final int surahNumber;
  final String surahName;
  final String surahArabic;
  final String hadith;
  final String source;
  final String moment;
  final List<int>? weekdays;
  final int hourStart;
  final int hourEnd;

  const SurahSuggestion({
    required this.surahNumber,
    required this.surahName,
    required this.surahArabic,
    required this.hadith,
    required this.source,
    required this.moment,
    this.weekdays,
    required this.hourStart,
    required this.hourEnd,
  });

  bool get isActiveNow {
    final now = DateTime.now();
    final hour = now.hour;
    final weekday = now.weekday;
    if (surahNumber == 18) {
      return (weekday == 4 && hour >= hourStart) || (weekday == 5 && hour < hourEnd);
    }
    if (weekdays != null && !weekdays!.contains(weekday)) return false;
    if (hourStart < hourEnd) return hour >= hourStart && hour < hourEnd;
    return hour >= hourStart || hour < hourEnd;
  }

  Future<bool> isReadToday() async {
    final ts = await _getCompletedTimestamp(surahNumber);
    if (ts == null) return false;
    final completedAt = DateTime.fromMillisecondsSinceEpoch(ts);
    final now = DateTime.now();
    DateTime periodStart, periodEnd;
    if (hourStart < hourEnd) {
      periodStart = DateTime(now.year, now.month, now.day, hourStart);
      periodEnd = DateTime(now.year, now.month, now.day, hourEnd);
    } else {
      final todayAtStart = DateTime(now.year, now.month, now.day, hourStart);
      if (now.isAfter(todayAtStart)) {
        periodStart = todayAtStart;
        periodEnd = todayAtStart.add(const Duration(days: 1)).add(Duration(hours: hourEnd));
      } else {
        periodStart = todayAtStart.subtract(const Duration(days: 1));
        periodEnd = todayAtStart;
      }
    }
    return completedAt.isAfter(periodStart) && completedAt.isBefore(periodEnd);
  }
}

class SuggestionService {
  static const List<SurahSuggestion> suggestions = [
    SurahSuggestion(
      surahNumber: 18, surahName: 'Al-Kahf', surahArabic: 'الكهف',
      hadith: '"Celui qui lit Al-Kahf le vendredi, une lumière lui illuminera l\'espace entre les deux vendredis."',
      source: 'Al-Hakim', moment: 'Du jeudi soir au vendredi soir',
      weekdays: [4, 5], hourStart: 20, hourEnd: 20,
    ),
    SurahSuggestion(
      surahNumber: 36, surahName: 'Ya-Sin', surahArabic: 'يس',
      hadith: '"Lisez Ya-Sin au matin, car ses bénédictions couvrent la journée."',
      source: 'Darimi', moment: 'Chaque matin',
      weekdays: null, hourStart: 5, hourEnd: 11,
    ),
    SurahSuggestion(
      surahNumber: 67, surahName: 'Al-Mulk', surahArabic: 'الملك',
      hadith: '"Il y a une sourate de trente versets qui intercèdera pour son lecteur jusqu\'à ce qu\'il soit pardonné."',
      source: 'Tirmidhi', moment: 'Chaque soir avant de dormir',
      weekdays: null, hourStart: 21, hourEnd: 6,
    ),
    SurahSuggestion(
      surahNumber: 32, surahName: 'As-Sajda', surahArabic: 'السجدة',
      hadith: '"Le Prophète ﷺ ne dormait pas avant d\'avoir lu As-Sajda et Al-Mulk."',
      source: 'Ahmad & Tirmidhi', moment: 'Chaque soir avant de dormir',
      weekdays: null, hourStart: 21, hourEnd: 6,
    ),
    SurahSuggestion(
      surahNumber: 56, surahName: 'Al-Waqi\'a', surahArabic: 'الواقعة',
      hadith: '"Celui qui récite Al-Waqi\'a chaque nuit ne sera jamais touché par la pauvreté."',
      source: 'Ibn Masoud', moment: 'Chaque soir',
      weekdays: null, hourStart: 21, hourEnd: 6,
    ),
  ];

  static List<SurahSuggestion> getActive() =>
      suggestions.where((s) => s.isActiveNow).toList();
}
