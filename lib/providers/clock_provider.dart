import 'package:flutter_riverpod/flutter_riverpod.dart';

/// L'horloge de l'app. En production : l'heure réelle. Les tests la remplacent
/// pour simuler un changement de jour.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
