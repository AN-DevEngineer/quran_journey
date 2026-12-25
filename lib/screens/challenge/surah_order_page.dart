import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_journey/providers/surah_order_provider.dart';

class SurahOrderPage extends ConsumerWidget {
  const SurahOrderPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(surahOrderProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF0D1B2A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A2E42),
        title: const Text(
          'Ordre des sourates',
          style: TextStyle(
            fontFamily: 'CormorantGaramond',
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: Color(0xFFD4A84B),
          ),
        ),
        iconTheme: const IconThemeData(color: Color(0xFFD4A84B)),
        elevation: 0,
      ),
      body: items.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: Color(0xFFD4A84B)),
        ),
        error: (_, _) => const Center(
          child: Text(
            'Erreur de chargement',
            style: TextStyle(color: Colors.redAccent),
          ),
        ),
        data: (surahs) {
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: surahs.length,
            itemBuilder: (context, index) {
              final item = surahs[index];
              final surahNumber = item.surah;
              final name = item.name;
              final proposed = item.proposed;
              final done = item.done;
              final coveredVerses = item.coveredVerses;
              final totalVerses = item.totalVerses;

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: done
                      ? const Color(0xFF2D7D6F).withValues(alpha: 0.15)
                      : proposed
                          ? const Color(0xFFD4A84B).withValues(alpha: 0.10)
                          : const Color(0xFF1A2E42),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: done
                        ? const Color(0xFF3A9E8E).withValues(alpha: 0.4)
                        : proposed
                            ? const Color(0xFFD4A84B).withValues(alpha: 0.3)
                            : const Color(0xFF243D56),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD4A84B).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          '${index + 1}',
                          style: const TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFD4A84B),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: TextStyle(
                              fontFamily: 'CormorantGaramond',
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: done
                                  ? const Color(0xFF3A9E8E)
                                  : proposed
                                      ? const Color(0xFFD4A84B)
                                      : const Color(0xFFE8DCC8),
                            ),
                          ),
                          Text(
                            'Sourate $surahNumber',
                            style: const TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 11,
                              color: Color(0xFF8A9BAD),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (done)
                      const Icon(Icons.check_circle_rounded,
                          color: Color(0xFF3A9E8E), size: 20)
                    else if (proposed)
                      Text(
                        '$coveredVerses / $totalVerses versets',
                        style: const TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFD4A84B),
                        ),
                      )
                    else
                      const Text(
                        'À venir',
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 11,
                          color: Color(0xFF8A9BAD),
                        ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
