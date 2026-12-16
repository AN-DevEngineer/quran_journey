import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_journey/models/hizb.dart';
import 'package:quran_journey/models/juz.dart';
import 'package:quran_journey/models/surah.dart';
import 'package:quran_journey/providers/progress_provider.dart';

class JuzHizbData {
  final List<Juz> juzList;
  final List<Hizb> hizbList;
  const JuzHizbData(this.juzList, this.hizbList);
}

final quranProvider =
    AsyncNotifierProvider<QuranNotifier, List<Surah>>(QuranNotifier.new);

class QuranNotifier extends AsyncNotifier<List<Surah>> {
  @override
  Future<List<Surah>> build() async => _load();

  Future<List<Surah>> _load() async {
    final raw = await rootBundle.loadString('assets/data/quran.json');
    final List data = json.decode(raw);
    final progressMap = await ref.read(progressProvider.notifier).getAllProgressMap();
    return data.map((j) => Surah.fromJson(j, progressMap)).toList();
  }

  Future<void> reload() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_load);
  }

  void updateVerse(int surahNumber, int verseNumber, bool isRead) {
    final surahs = state.value;
    if (surahs == null) return;
    for (final s in surahs) {
      if (s.surah == surahNumber) {
        for (final v in s.verses) {
          if (v.verse == verseNumber) { v.read = isRead; break; }
        }
        break;
      }
    }
    state = AsyncData(List.from(surahs));
  }
}

final juzHizbProvider = FutureProvider<JuzHizbData>((ref) async {
  final raw = await rootBundle.loadString('assets/data/juz_hizb.json');
  final data = json.decode(raw) as Map<String, dynamic>;
  final juzList = (data['juz'] as List).map((e) => Juz.fromJson(e)).toList();
  final hizbList = (data['hizb'] as List).map((e) => Hizb.fromJson(e)).toList();
  return JuzHizbData(juzList, hizbList);
});
