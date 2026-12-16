import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_journey/providers/challenge_provider.dart';
import 'package:quran_journey/providers/chars_progress_provider.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:quran_journey/providers/quran_provider.dart';

class StatsPage extends ConsumerWidget {
  const StatsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progressAsync = ref.watch(progressProvider);
    final quranAsync = ref.watch(quranProvider);
    final juzHizbAsync = ref.watch(juzHizbProvider);
    final challengeAsync = ref.watch(challengeProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF0D1B2A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A2E42),
        automaticallyImplyLeading: false,
        elevation: 0,
        title: Text('Statistiques',
            style: TextStyle(fontFamily: 'CormorantGaramond',
                fontSize: 22, fontWeight: FontWeight.w700, color: const Color(0xFFD4A84B))),
      ),
      body: progressAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: Color(0xFFD4A84B))),
        error: (e, _) => Center(child: Text('Erreur: $e')),
        data: (progress) => quranAsync.when(
          loading: () => const Center(child: CircularProgressIndicator(color: Color(0xFFD4A84B))),
          error: (e, _) => Center(child: Text('Erreur: $e')),
          data: (surahs) {
            // Versets : pour les textes
            final total = surahs.fold(0, (p, s) => p + s.totalVerses);
            final read = surahs.fold(0, (p, s) => p + s.readCount);

            // Caractères : pour l'anneau
            final chars = ref.watch(charsProgressProvider);
            final globalPct = chars.total > 0 ? chars.read / chars.total : 0.0;

            final juzHizb = juzHizbAsync.value;
            final juzList = juzHizb?.juzList ?? [];
            final hizbList = juzHizb?.hizbList ?? [];

            int juzRead = 0;
            for (final j in juzList) {
              bool all = true;
              for (int sn = j.start.surah; sn <= j.end.surah && all; sn++) {
                try {
                  final s = surahs.firstWhere((s) => s.surah == sn);
                  for (final v in s.verses) {
                    if (v.verse == 0) continue;
                    if (sn == j.start.surah && v.verse < j.start.verse) continue;
                    if (sn == j.end.surah && v.verse > j.end.verse) continue;
                    if (!v.read) { all = false; break; }
                  }
                } catch (_) { all = false; }
              }
              if (all && juzList.isNotEmpty) juzRead++;
            }

            int hizbRead = 0;
            for (final h in hizbList) {
              bool all = true;
              for (int sn = h.start.surah; sn <= h.end.surah && all; sn++) {
                try {
                  final s = surahs.firstWhere((s) => s.surah == sn);
                  for (final v in s.verses) {
                    if (v.verse == 0) continue;
                    if (sn == h.start.surah && v.verse < h.start.verse) continue;
                    if (sn == h.end.surah && v.verse > h.end.verse) continue;
                    if (!v.read) { all = false; break; }
                  }
                } catch (_) { all = false; }
              }
              if (all && hizbList.isNotEmpty) hizbRead++;
            }

            final surahRead = surahs.where((s) => s.isCompleted).length;
            final weekData = progress.last7Days.map((d) => d.versesRead).toList();
            final maxWeek = weekData.isEmpty ? 1 : weekData.reduce((a, b) => a > b ? a : b);

            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Anneau global
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                        gradient: const LinearGradient(
                            colors: [Color(0xFF1A2E42), Color(0xFF243D56)],
                            begin: Alignment.topLeft, end: Alignment.bottomRight),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: const Color(0xFFD4A84B).withValues(alpha: 0.3))),
                    child: Column(children: [
                      _ProgressRing(progress: globalPct),
                      const SizedBox(height: 10),
                      Text('$read versets lus sur $total',
                          style: TextStyle(fontFamily: 'Nunito',fontSize: 15, fontWeight: FontWeight.w600, color: const Color(0xFFE8DCC8))),
                      const SizedBox(height: 4),
                      Text(
                        globalPct == 0 ? 'Commencez votre voyage ✨'
                            : globalPct < 0.5 ? 'Continuez, vous avancez ! 🌙'
                            : 'MashAllah, presque à mi-chemin ⭐',
                        style: TextStyle(fontFamily: 'Nunito',fontSize: 13, color: const Color(0xFF8A9BAD), fontStyle: FontStyle.italic),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: _MiniCard(title: 'Sourates', count: surahRead, total: 114, color: const Color(0xFFD4A84B))),
                    const SizedBox(width: 10),
                    Expanded(child: _MiniCard(title: 'Juz', count: juzRead, total: 30, color: const Color(0xFF3A9E8E))),
                    const SizedBox(width: 10),
                    Expanded(child: _MiniCard(title: 'Hizb', count: hizbRead, total: 60, color: const Color(0xFF9C7A2E))),
                  ]),
                  const SizedBox(height: 10),
                  // Streak
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                        color: const Color(0xFF1A2E42),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFF243D56))),
                    child: Row(children: [
                      const Icon(Icons.local_fire_department_rounded, color: Color(0xFFD4A84B), size: 28),
                      const SizedBox(width: 14),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Streak actuel', style: TextStyle(fontFamily: 'Nunito',fontSize: 11, color: const Color(0xFF8A9BAD))),
                        Text('${progress.currentStreak} jour${progress.currentStreak > 1 ? "s" : ""}',
                            style: TextStyle(fontFamily: 'Nunito',fontSize: 16, fontWeight: FontWeight.w700, color: const Color(0xFFD4A84B))),
                      ])),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text('Record', style: TextStyle(fontFamily: 'Nunito',fontSize: 11, color: const Color(0xFF8A9BAD))),
                        Text('${progress.recordStreak} jour${progress.recordStreak > 1 ? "s" : ""}',
                            style: TextStyle(fontFamily: 'Nunito',fontSize: 16, fontWeight: FontWeight.w700, color: const Color(0xFF3A9E8E))),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  // Graphique 7 jours
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                        color: const Color(0xFF1A2E42),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFF243D56))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('7 derniers jours',
                          style: TextStyle(fontFamily: 'Nunito',fontSize: 15, fontWeight: FontWeight.w700, color: const Color(0xFFE8DCC8))),
                      const SizedBox(height: 4),
                      Text('Versets lus par jour',
                          style: TextStyle(fontFamily: 'Nunito',fontSize: 12, color: const Color(0xFF8A9BAD))),
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 130,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: List.generate(7, (i) {
                            final val = weekData.length > i ? weekData[i] : 0;
                            final ratio = maxWeek > 0 ? val / maxWeek : 0.0;
                            const days = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
                            final wi = DateTime.now().weekday - 1;
                            final di = ((wi - (6 - i)) % 7 + 7) % 7;
                            final isToday = i == 6;
                            return Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                              if (val > 0)
                                Padding(padding: const EdgeInsets.only(bottom: 4),
                                    child: Text('$val', style: TextStyle(fontFamily: 'Nunito',
                                        fontSize: 9, color: const Color(0xFFD4A84B), fontWeight: FontWeight.w700))),
                              AnimatedContainer(
                                duration: Duration(milliseconds: 400 + i * 60),
                                curve: Curves.easeOut,
                                width: 28,
                                height: ratio > 0 ? ratio * 70 + 4 : 4,
                                decoration: BoxDecoration(
                                    color: isToday ? const Color(0xFFD4A84B) : const Color(0xFF3A9E8E),
                                    borderRadius: BorderRadius.circular(6)),
                              ),
                              const SizedBox(height: 6),
                              Text(days[di], style: TextStyle(fontFamily: 'Nunito',
                                  fontSize: 11,
                                  color: isToday ? const Color(0xFFD4A84B) : const Color(0xFF8A9BAD),
                                  fontWeight: isToday ? FontWeight.w700 : FontWeight.w400)),
                            ]);
                          }),
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  // Challenges
                  challengeAsync.whenOrNull(data: (ch) => Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                        color: const Color(0xFF1A2E42),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFF243D56))),
                    child: Row(children: [
                      const Icon(Icons.local_fire_department_rounded, color: Color(0xFFD4A84B), size: 24),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Challenges — cycle', style: TextStyle(fontFamily: 'Nunito',fontSize: 11, color: const Color(0xFF8A9BAD))),
                        Text('${ch.proposedCount} / 114 sourates proposées',
                            style: TextStyle(fontFamily: 'Nunito',fontSize: 14, fontWeight: FontWeight.w700, color: const Color(0xFFE8DCC8))),
                        const SizedBox(height: 6),
                        ClipRRect(borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                                value: ch.proposedCount / 114, minHeight: 4,
                                backgroundColor: const Color(0xFF243D56),
                                valueColor: const AlwaysStoppedAnimation(Color(0xFFD4A84B)))),
                      ])),
                    ]),
                  )) ?? const SizedBox.shrink(),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _confirmReset(context, ref),
                      icon: const Icon(Icons.refresh_rounded, color: Colors.redAccent, size: 18),
                      label: Text('Réinitialiser la progression',
                          style: TextStyle(fontFamily: 'Nunito',fontSize: 14, fontWeight: FontWeight.w700, color: Colors.redAccent)),
                      style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          side: const BorderSide(color: Colors.redAccent),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A2E42),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Réinitialiser ?',
            style: TextStyle(fontFamily: 'CormorantGaramond',fontSize: 22, color: const Color(0xFFD4A84B), fontWeight: FontWeight.w700)),
        content: Text('Cette action supprimera toute votre progression. Irréversible.',
            style: TextStyle(fontFamily: 'Nunito',fontSize: 14, color: const Color(0xFF8A9BAD))),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx, rootNavigator: true).pop(false),
              child: Text('Annuler', style: TextStyle(fontFamily: 'Nunito',color: const Color(0xFF8A9BAD)))),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx, rootNavigator: true).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            child: Text('Réinitialiser', style: TextStyle(fontFamily: 'Nunito',fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(progressProvider.notifier).resetAll();
      await ref.read(challengeProvider.notifier).reset();
      await ref.read(quranProvider.notifier).reload();
      if (context.mounted) context.go('/lecture');
    }
  }
}

class _ProgressRing extends StatelessWidget {
  final double progress;
  const _ProgressRing({required this.progress});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 140, height: 140,
      child: CustomPaint(
        painter: _RingPainter(progress: progress),
        child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${(progress * 100).toStringAsFixed(1)}%',
              style: TextStyle(fontFamily: 'CormorantGaramond',fontSize: 28, fontWeight: FontWeight.w700, color: const Color(0xFFD4A84B))),
          Text('du Coran', style: TextStyle(fontFamily: 'Nunito',fontSize: 11, color: const Color(0xFF8A9BAD))),
        ])),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  _RingPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 12) / 2;
    canvas.drawCircle(center, radius, Paint()
      ..color = const Color(0xFF243D56)
      ..strokeWidth = 10
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round);
    if (progress > 0) {
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius),
          -pi / 2, 2 * pi * progress, false, Paint()
            ..color = const Color(0xFFD4A84B)
            ..strokeWidth = 10
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress;
}

class _MiniCard extends StatelessWidget {
  final String title;
  final int count, total;
  final Color color;
  const _MiniCard({required this.title, required this.count, required this.total, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: const Color(0xFF1A2E42),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF243D56))),
      child: Column(children: [
        Text('$count', style: TextStyle(fontFamily: 'CormorantGaramond',fontSize: 26, fontWeight: FontWeight.w700, color: color)),
        Text('/ $total', style: TextStyle(fontFamily: 'Nunito',fontSize: 11, color: const Color(0xFF8A9BAD))),
        const SizedBox(height: 6),
        Text(title, style: TextStyle(fontFamily: 'Nunito',fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF8A9BAD))),
      ]),
    );
  }
}
