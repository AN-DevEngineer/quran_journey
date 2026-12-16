class DailyAggregate {
  final String date;
  final int versesRead;
  final int challengesCompleted;
  final bool adhkarMorning;
  final bool adhkarEvening;
  final bool adhkarNight;
  final int streak;

  const DailyAggregate({
    required this.date,
    this.versesRead = 0,
    this.challengesCompleted = 0,
    this.adhkarMorning = false,
    this.adhkarEvening = false,
    this.adhkarNight = false,
    this.streak = 0,
  });

  factory DailyAggregate.fromMap(Map<String, dynamic> map) {
    return DailyAggregate(
      date: map['date'] as String,
      versesRead: (map['verses_read'] as int?) ?? 0,
      challengesCompleted: (map['challenges_completed'] as int?) ?? 0,
      adhkarMorning: ((map['adhkar_morning'] as int?) ?? 0) == 1,
      adhkarEvening: ((map['adhkar_evening'] as int?) ?? 0) == 1,
      adhkarNight: ((map['adhkar_night'] as int?) ?? 0) == 1,
      streak: (map['streak'] as int?) ?? 0,
    );
  }
}
