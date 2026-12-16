import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_journey/providers/quran_provider.dart';
import 'package:quran_journey/utils/challenge_service.dart';

class SurahOrderPage extends ConsumerStatefulWidget {
  const SurahOrderPage({super.key});

  @override
  ConsumerState<SurahOrderPage> createState() => _SurahOrderPageState();
}

class _SurahOrderPageState extends ConsumerState<SurahOrderPage> {
  late Future<List<int>> _orderFuture;
  late ChallengeService _service;

  @override
  void initState() {
    super.initState();
    _service = ChallengeService();
    _orderFuture = _service.getSurahOrder();
  }

  @override
  Widget build(BuildContext context) {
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
      body: FutureBuilder<List<int>>(
        future: _orderFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFFD4A84B)),
            );
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(
              child: Text(
                'Erreur de chargement',
                style: TextStyle(color: Colors.redAccent),
              ),
            );
          }
          final order = snapshot.data!;
          return FutureBuilder<List<Map<String, dynamic>>>(
            future: _loadSurahData(order),
            builder: (context, dataSnapshot) {
              if (dataSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: Color(0xFFD4A84B)),
                );
              }
              if (!dataSnapshot.hasData) {
                return const SizedBox.shrink();
              }
              final surahs = dataSnapshot.data!;
              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: surahs.length,
                itemBuilder: (context, index) {
                  final item = surahs[index];
                  final surahNumber = item['surah'] as int;
                  final name = item['name'] as String;
                  final proposed = item['proposed'] as bool;
                  final done = item['done'] as bool;
                  final proposedCount = item['proposedCount'] as int;
                  final totalBlocks = item['totalBlocks'] as int;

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
                            '$proposedCount / $totalBlocks blocs',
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
          );
        },
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _loadSurahData(List<int> order) async {
    final quran = await ref.read(quranProvider.future);
    final allSurahs = quran
        .map((s) => {
              'surah': s.surah,
              'name': s.name,
              'total_verses': s.totalVerses,
            })
        .toList();

    final List<Map<String, dynamic>> result = [];
    for (int n in order) {
      final surah = quran.firstWhere((s) => s.surah == n);
      final status = await _service.getSurahStatus(n, allSurahs: allSurahs);
      result.add({
        'surah': n,
        'name': surah.name,
        'proposed': status['proposed'] as bool,
        'done': status['done'] as bool,
        'proposedCount': status['proposedCount'] as int,
        'completedCount': status['completedCount'] as int,
        'totalBlocks': status['totalBlocks'] as int,
      });
    }
    return result;
  }
}