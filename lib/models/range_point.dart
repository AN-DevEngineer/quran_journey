class RangePoint {
  final int surah;
  final int verse;
  RangePoint({required this.surah, required this.verse});
  factory RangePoint.fromJson(Map<String, dynamic> json) =>
      RangePoint(surah: json['surah'], verse: json['verse']);
}
