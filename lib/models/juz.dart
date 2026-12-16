import 'package:quran_journey/models/range_point.dart';
import 'package:quran_journey/models/surah.dart';

class Juz {
  final int number;
  final RangePoint start;
  final RangePoint end;

  Juz({required this.number, required this.start, required this.end});

  factory Juz.fromJson(Map<String, dynamic> json) => Juz(
    number: json['juz_number'],
    start: RangePoint.fromJson(json['start']),
    end: RangePoint.fromJson(json['end']),
  );

  /// Vérifie si tous les versets trackables de ce Juz sont cochés.
  bool isCompleted(List<Surah> surahs) {
    for (int sn = start.surah; sn <= end.surah; sn++) {
      try {
        final surah = surahs.firstWhere((s) => s.surah == sn);
        for (final v in surah.verses) {
          if (v.verse == 0) continue; // Basmala
          if (sn == start.surah && v.verse < start.verse) continue;
          if (sn == end.surah && v.verse > end.verse) continue;
          if (!v.read) return false;
        }
      } catch (_) {
        return false;
      }
    }
    return true;
  }
}
