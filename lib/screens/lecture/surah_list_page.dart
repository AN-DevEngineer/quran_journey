import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:quran_journey/providers/quran_provider.dart';

class SurahListPage extends ConsumerStatefulWidget {
  const SurahListPage({super.key});

  @override
  ConsumerState<SurahListPage> createState() => _SurahListPageState();
}

class _SurahListPageState extends ConsumerState<SurahListPage> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final quranAsync = ref.watch(quranProvider);

    return quranAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: Color(0xFFD4A84B))),
      error: (e, _) => Center(child: Text('Erreur: $e')),
      data: (allSurahs) {
        final surahs = allSurahs.where((s) =>
          s.name.toLowerCase().contains(_search.toLowerCase()) ||
          s.surah.toString().contains(_search)).toList();

        return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              style: TextStyle(fontFamily: 'Nunito',color: const Color(0xFFE8DCC8)),
              decoration: InputDecoration(
                hintText: 'Rechercher une sourate...',
                hintStyle: TextStyle(fontFamily: 'Nunito',color: const Color(0xFF8A9BAD)),
                prefixIcon: const Icon(Icons.search, color: Color(0xFF8A9BAD)),
                filled: true,
                fillColor: const Color(0xFF1A2E42),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: surahs.length,
              itemBuilder: (ctx, i) {
                final s = surahs[i];
                final isCompleted = s.isCompleted;

                return GestureDetector(
                  onTap: () => context.push('/lecture/surah',
                    extra: {'surah': s}),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1A2E42),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isCompleted
                            ? const Color(0xFF3A9E8E).withValues(alpha: 0.5)
                            : const Color(0xFF243D56)),
                    ),
                    child: Row(children: [
                      Container(
                        width: 40, height: 40,
                        decoration: BoxDecoration(
                          color: isCompleted
                              ? const Color(0xFF2D7D6F)
                              : const Color(0xFF243D56),
                          borderRadius: BorderRadius.circular(10)),
                        child: Center(child: Text('${s.surah}',
                          style: TextStyle(fontFamily: 'Nunito',
                            fontSize: 13, fontWeight: FontWeight.w700,
                            color: isCompleted
                                ? Colors.white
                                : const Color(0xFFD4A84B)))),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.name, style: TextStyle(fontFamily: 'Nunito',
                            fontSize: 15, fontWeight: FontWeight.w700,
                            color: const Color(0xFFE8DCC8))),
                          const SizedBox(height: 3),
                          Text('${s.readCount}/${s.totalVerses} versets',
                            style: TextStyle(fontFamily: 'Nunito',
                              fontSize: 11, color: const Color(0xFF8A9BAD))),
                          const SizedBox(height: 5),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: LinearProgressIndicator(
                              value: s.charsProgress, minHeight: 3,
                              backgroundColor: const Color(0xFF243D56),
                              valueColor: AlwaysStoppedAnimation(
                                isCompleted
                                    ? const Color(0xFF3A9E8E)
                                    : const Color(0xFFD4A84B)))),
                        ],
                      )),
                      const SizedBox(width: 8),
                      if (isCompleted)
                        GestureDetector(
                          onTap: () async {
                            await ref.read(progressProvider.notifier)
                                .unmarkVerses(s.surah,
                                  s.trackableVerses.map((v) => v.verse).toList());
                            await ref.read(progressProvider.notifier)
                                .clearSurahCompleted(s.surah);
                            ref.read(quranProvider.notifier).reload();
                          },
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: const Color(0xFF243D56),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFF3A9E8E).withValues(alpha: 0.4))),
                            child: const Icon(Icons.refresh_rounded,
                              color: Color(0xFF3A9E8E), size: 15)),
                        )
                      else
                        Icon(Icons.chevron_right_rounded,
                          color: const Color(0xFF8A9BAD).withValues(alpha: 0.5),
                          size: 18),
                    ]),
                  ),
                );
              },
            ),
          ),
        ]);
      },
    );
  }
}
