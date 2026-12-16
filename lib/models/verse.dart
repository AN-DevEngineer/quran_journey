class Verse {
  final int verse;
  final String text;
  final int totalChars;
  bool read;

  Verse({
    required this.verse,
    required this.text,
    required this.totalChars,
    required this.read,
  });

  factory Verse.fromJson(Map<String, dynamic> json) => Verse(
    verse: json['verse'],
    text: json['text'],
    totalChars: json['total_chars'] ?? (json['text'] as String).length,
    read: json['read'] ?? false,
  );
}