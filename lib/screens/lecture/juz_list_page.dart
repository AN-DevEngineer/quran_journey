import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:quran_journey/providers/quran_provider.dart';

class JuzListPage extends ConsumerWidget {
  const JuzListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quranAsync  = ref.watch(quranProvider);
    final juzHizbAsync = ref.watch(juzHizbProvider);

    if (!quranAsync.hasValue || !juzHizbAsync.hasValue) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFD4A84B)));
    }

    final surahs  = quranAsync.value!;
    final juzList = juzHizbAsync.value!.juzList;

    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: juzList.length,
      itemBuilder: (ctx, i) {
        final juz = juzList[i];
        int total = 0, readCount = 0;
        int totalChars = 0, readChars = 0;
        for (int sn = juz.start.surah; sn <= juz.end.surah; sn++) {
          try {
            final surah = surahs.firstWhere((s) => s.surah == sn);
            for (final v in surah.verses) {
              if (v.verse == 0) continue;
              if (sn == juz.start.surah && v.verse < juz.start.verse) continue;
              if (sn == juz.end.surah   && v.verse > juz.end.verse)   continue;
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
          onTap: () => context.push('/lecture/juz/details',extra: {'juz': juz, 'surahs': surahs}),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1A2E42),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isCompleted
                    ? const Color(0xFF3A9E8E).withValues(alpha: 0.5)
                    : const Color(0xFF243D56)),
            ),
            child: Row(children: [
              Container(
                width: 48, height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isCompleted
                        ? [const Color(0xFF2D7D6F), const Color(0xFF3A9E8E)]
                        : [const Color(0xFF9C7A2E).withValues(alpha: 0.4),
                           const Color(0xFFD4A84B).withValues(alpha: 0.2)],
                    begin: Alignment.topLeft, end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(12)),
                child: Center(child: Text('${juz.number}',
                  style: TextStyle(fontFamily: 'CormorantGaramond',
                    fontSize: 20, fontWeight: FontWeight.w700,
                    color: isCompleted ? Colors.white : const Color(0xFFD4A84B)))),
              ),
              const SizedBox(width: 14),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Juz ${juz.number}',
                    style: TextStyle(fontFamily: 'Nunito',
                      fontSize: 15, fontWeight: FontWeight.w700,
                      color: const Color(0xFFE8DCC8))),
                  const SizedBox(height: 3),
                  Text('$readCount / $total versets lus',
                    style: TextStyle(fontFamily: 'Nunito',
                      fontSize: 11, color: const Color(0xFF8A9BAD))),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: progress, minHeight: 4,
                      backgroundColor: const Color(0xFF243D56),
                      valueColor: AlwaysStoppedAnimation(
                        isCompleted
                            ? const Color(0xFF3A9E8E)
                            : const Color(0xFFD4A84B)))),
                ],
              )),
              const SizedBox(width: 10),
              if (isCompleted)
                GestureDetector(
                  onTap: () async {
                    for (int sn = juz.start.surah; sn <= juz.end.surah; sn++) {
                      try {
                        final surah = surahs.firstWhere((s) => s.surah == sn);
                        final verses = surah.verses.where((v) {
                          if (v.verse == 0) return false;
                          if (sn == juz.start.surah && v.verse < juz.start.verse) return false;
                          if (sn == juz.end.surah   && v.verse > juz.end.verse)   return false;
                          return true;
                        }).map((v) => v.verse).toList();
                        await ref.read(progressProvider.notifier)
                            .unmarkVerses(sn, verses);
                      } catch (_) {}
                    }
                    await ref.read(progressProvider.notifier).unlogJuzCompleted();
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
                Text('${(progress * 100).toStringAsFixed(0)}%',
                  style: TextStyle(fontFamily: 'Nunito',
                    fontSize: 13, fontWeight: FontWeight.w800,
                    color: const Color(0xFFD4A84B))),
            ]),
          ),
        );
      },
    );
  }
}
