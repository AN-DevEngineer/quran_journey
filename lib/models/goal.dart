// goal.dart
//
// Un objectif : une liste de juz (pas forcément consécutifs) à lire entre deux
// dates. Les dates sont des chaînes "AAAA-MM-JJ", comme partout dans l'app.

enum GoalStatus {
  /// En cours (un seul objectif actif à la fois).
  active,

  /// Tous les versets des juz choisis ont été lus.
  completed,

  /// La date de fin est passée sans que tout soit lu.
  expired,

  /// Arrêté à la main.
  abandoned,
}

class Goal {
  final int? id;

  /// Numéros de juz choisis, triés (ex. [12, 17, 18, 19, 20]).
  final List<int> juz;

  final String startDate;
  final String endDate;
  final GoalStatus status;

  /// Date à laquelle l'objectif a quitté l'état « actif » (null s'il l'est).
  final String? closedDate;

  const Goal({
    this.id,
    required this.juz,
    required this.startDate,
    required this.endDate,
    this.status = GoalStatus.active,
    this.closedDate,
  });

  factory Goal.fromMap(Map<String, dynamic> map) => Goal(
        id: map['id'] as int?,
        juz: decodeJuz(map['juz'] as String),
        startDate: map['start_date'] as String,
        endDate: map['end_date'] as String,
        status: GoalStatus.values.byName(map['status'] as String),
        closedDate: map['closed_date'] as String?,
      );

  /// Valeurs à écrire en base (sans l'id, attribué par SQLite).
  Map<String, Object?> toMap() => {
        'juz': encodeJuz(juz),
        'start_date': startDate,
        'end_date': endDate,
        'status': status.name,
        'closed_date': closedDate,
      };

  bool get isActive => status == GoalStatus.active;

  /// [12, 17, 18] → "12,17,18" (trié, sans doublon).
  static String encodeJuz(Iterable<int> juz) =>
      (juz.toSet().toList()..sort()).join(',');

  /// "12,17,18" → [12, 17, 18].
  static List<int> decodeJuz(String raw) =>
      raw.isEmpty ? <int>[] : raw.split(',').map(int.parse).toList();
}
