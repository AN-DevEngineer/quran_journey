import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_journey/providers/quran_provider.dart';

/// Progression globale en caractères, calculée à partir de quranProvider.
/// Retourne un enregistrement : (read: caractères lus, total: caractères totaux).
final charsProgressProvider = Provider<({int read, int total})>((ref) {
  
  final surahsAsync = ref.watch(quranProvider);
  final surahs = surahsAsync.value ?? [];

  int read = 0;
  int total = 0;
  
  for (final surah in surahs) {
    total += surah.trackableChars;
    read += surah.readChars;
  
  }
  return (read: read, total: total);
});