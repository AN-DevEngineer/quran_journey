/// Un verset lu un jour donné (une ligne du journal de lecture).
class ReadVerse {
  /// Date « AAAA-MM-JJ ».
  final String date;
  final int surah;
  final int verse;

  const ReadVerse(this.date, this.surah, this.verse);

  @override
  bool operator ==(Object other) =>
      other is ReadVerse &&
      other.date == date &&
      other.surah == surah &&
      other.verse == verse;

  @override
  int get hashCode => Object.hash(date, surah, verse);

  @override
  String toString() => 'ReadVerse($date, $surah:$verse)';
}
