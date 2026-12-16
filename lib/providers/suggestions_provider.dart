import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_journey/providers/progress_provider.dart'; // à ajouter
import 'package:quran_journey/utils/suggestion_service.dart';

class SuggestionWithStatus {
  final SurahSuggestion suggestion;
  final bool isReadToday;
  SuggestionWithStatus(this.suggestion, this.isReadToday);
}

final suggestionsProvider = FutureProvider<List<SuggestionWithStatus>>((ref) async {
  // Écouter progressProvider pour se recharger automatiquement
  ref.watch(progressProvider);
  final active = SuggestionService.getActive();
  final results = <SuggestionWithStatus>[];
  for (final s in active) {
    final isRead = await s.isReadToday();
    results.add(SuggestionWithStatus(s, isRead));
  }
  return results;
});