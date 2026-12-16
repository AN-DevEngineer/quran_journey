import 'package:quran_journey/models/verse.dart';

class Surah {
  final int surah;
  final String name;
  final List<Verse> verses;
  final int totalChars;

  Surah({
    required this.surah,
    required this.name,
    required this.verses,
    required this.totalChars,
  });

  factory Surah.fromJson(Map<String, dynamic> json, Map<String, bool> progressMap) {
    final versesJson = json['verses'] as List;
    final verses = <Verse>[];
    for (var vJson in versesJson) {
      final verse = Verse.fromJson(vJson);
      final key = 's${json['surah']}_v${verse.verse}';
      verse.read = progressMap[key] ?? false;
      verses.add(verse);
    }
    final total = verses.fold<int>(0, (sum, v) => sum + v.totalChars);
    return Surah(
      surah: json['surah'],
      name: json['name'],
      verses: verses,
      totalChars: total,
    );
  }

  // Only count numbered verses (verse > 0), not the Basmala (verse == 0)
  List<Verse> get trackableVerses => verses.where((v) => v.verse > 0).toList();

  int get totalVerses => trackableVerses.length;

  double get progress {
    if (trackableVerses.isEmpty) return 0;
    return trackableVerses.where((v) => v.read).length / trackableVerses.length;
  }

  bool get isCompleted =>
      trackableVerses.isNotEmpty && trackableVerses.every((v) => v.read);

  int get readCount => trackableVerses.where((v) => v.read).length;

  // ── Caractères ─────────────────────────────────────────────────

  /// Nombre total de caractères des versets trackables (hors Basmala).
  int get trackableChars =>
      trackableVerses.fold<int>(0, (sum, v) => sum + v.totalChars);

  /// Nombre de caractères lus parmi les versets trackables.
  int get readChars =>
      trackableVerses.where((v) => v.read).fold<int>(0, (sum, v) => sum + v.totalChars);

  /// Progression en caractères (0.0 à 1.0).
  double get charsProgress {
    final total = trackableChars;
    if (total == 0) return 0;
    return readChars / total;
  }
}