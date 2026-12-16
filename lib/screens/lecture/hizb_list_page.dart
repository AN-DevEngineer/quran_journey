import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:quran_journey/providers/quran_provider.dart';

class HizbListPage extends ConsumerWidget {
  const HizbListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quranAsync   = ref.watch(quranProvider);
    final juzHizbAsync = ref.watch(juzHizbProvider);

    if (!quranAsync.hasValue || !juzHizbAsync.hasValue) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFD4A84B)));
    }

    final surahs   = quranAsync.value!;
    final hizbList = juzHizbAsync.value!.hizbList;

    return GridView.builder(
      padding: const EdgeInsets.all(14),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.2,
      ),
      itemCount: hizbList.length,
      itemBuilder: (ctx, i) {
        final hizb = hizbList[i];
        int total = 0, readCount = 0;
        int totalChars = 0, readChars = 0;
        for (int sn = hizb.start.surah; sn <= hizb.end.surah; sn++) {
          try {
            final surah = surahs.firstWhere((s) => s.surah == sn);
            for (final v in surah.verses) {
              if (v.verse == 0) continue;
              if (sn == hizb.start.surah && v.verse < hizb.start.verse) continue;
              if (sn == hizb.end.surah   && v.verse > hizb.end.verse)   continue;
              total++;
              totalChars += v.totalChars;
              if (v.read) {
                readCount++;
                readChars += v.totalChars;
              }
            }
          } catch (_) {}
        }
        final progress    = totalChars > 0 ? readChars / totalChars : 0.0;
        final isCompleted = readCount == total && total > 0;

        return GestureDetector(
          onTap: () => context.push('/lecture/hizb/details', extra: {'hizb': hizb, 'surahs': surahs}),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF1A2E42),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isCompleted
                    ? const Color(0xFF3A9E8E).withValues(alpha: 0.5)
                    : const Color(0xFF243D56)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Hizb',
                        style: TextStyle(fontFamily: 'Nunito',
                          fontSize: 11, color: const Color(0xFF8A9BAD),
                          fontWeight: FontWeight.w600)),
                      if (isCompleted)
                        GestureDetector(
                          onTap: () async {
                            for (int sn = hizb.start.surah; sn <= hizb.end.surah; sn++) {
                              try {
                                final surah = surahs.firstWhere((s) => s.surah == sn);
                                final verses = surah.verses.where((v) {
                                  if (v.verse == 0) return false;
                                  if (sn == hizb.start.surah && v.verse < hizb.start.verse) return false;
                                  if (sn == hizb.end.surah   && v.verse > hizb.end.verse)   return false;
                                  return true;
                                }).map((v) => v.verse).toList();
                                await ref.read(progressProvider.notifier)
                                    .unmarkVerses(sn, verses);
                              } catch (_) {}
                            }
                            await ref.read(progressProvider.notifier).unlogHizbCompleted();
                            ref.read(quranProvider.notifier).reload();
                          },
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF243D56),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color(0xFF3A9E8E).withValues(alpha: 0.4))),
                            child: const Icon(Icons.refresh_rounded,
                              color: Color(0xFF3A9E8E), size: 13)),
                        ),
                    ],
                  ),
                  Text('${hizb.number}',
                    style: TextStyle(fontFamily: 'CormorantGaramond',
                      fontSize: 30, fontWeight: FontWeight.w700,
                      color: isCompleted
                          ? const Color(0xFF3A9E8E)
                          : const Color(0xFFD4A84B))),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: progress, minHeight: 4,
                          backgroundColor: const Color(0xFF243D56),
                          valueColor: AlwaysStoppedAnimation(
                            isCompleted
                                ? const Color(0xFF3A9E8E)
                                : const Color(0xFFD4A84B)))),
                      const SizedBox(height: 4),
                      Text('${(progress * 100).toStringAsFixed(0)}%',
                        style: TextStyle(fontFamily: 'Nunito',
                          fontSize: 10, color: const Color(0xFF8A9BAD))),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
