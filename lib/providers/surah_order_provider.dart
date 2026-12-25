import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_journey/providers/quran_provider.dart';
import 'package:quran_journey/utils/challenge_catalog.dart';
import 'package:quran_journey/utils/challenge_service.dart';

/// Une ligne de la page « Ordre des sourates ».
class SurahOrderItem {
  final int surah;
  final String name;
  final bool proposed;
  final bool done;
  final int coveredVerses;
  final int totalVerses;

  const SurahOrderItem({
    required this.surah,
    required this.name,
    required this.proposed,
    required this.done,
    required this.coveredVerses,
    required this.totalVerses,
  });
}

/// Les sourates dans l'ordre de proposition, avec leur avancement. Recalculé à
/// chaque ouverture de la page.
final surahOrderProvider =
    FutureProvider.autoDispose<List<SurahOrderItem>>((ref) async {
  final catalog =
      ChallengeCatalog.fromSurahs(await ref.read(quranProvider.future));
  final service = ChallengeService();
  final order = await service.getSurahOrder();

  final items = <SurahOrderItem>[];
  for (final n in order) {
    final status = await service.getSurahStatus(n, catalog: catalog);
    items.add(SurahOrderItem(
      surah: n,
      name: catalog.nameOf(n),
      proposed: status['proposed'] as bool,
      done: status['done'] as bool,
      coveredVerses: status['coveredVerses'] as int,
      totalVerses: status['totalVerses'] as int,
    ));
  }
  return items;
});
