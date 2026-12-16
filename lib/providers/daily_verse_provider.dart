import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_journey/models/surah.dart';
import 'package:quran_journey/models/verse.dart';
import 'package:quran_journey/providers/quran_provider.dart';

final dailyVerseProvider = Provider<({Surah surah, Verse verse})?>((ref) {
  final surahs = ref.watch(quranProvider).value;
  if (surahs == null) return null;
  final total = surahs.fold(0, (p, s) => p + s.verses.length);
  if (total == 0) return null;
  final key = DateTime.now().toIso8601String().substring(0, 10);
  final idx = _hash(key) % total;
  int i = 0;
  for (final s in surahs) {
    for (final v in s.verses) {
      if (i == idx) return (surah: s, verse: v);
      i++;
    }
  }
  return null;
});

int _hash(String s) {
  int h = 0;
  for (int i = 0; i < s.length; i++) {
    h = (h * 31 + s.codeUnitAt(i)) & 0xFFFFFFFF;
  }
  return h;
}
