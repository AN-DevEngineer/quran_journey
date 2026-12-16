import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_journey/models/hizb.dart';
import 'package:quran_journey/models/surah.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:quran_journey/providers/quran_provider.dart';
import 'package:quran_journey/providers/settings_provider.dart';
import 'package:quran_journey/widgets/font_size_bar.dart';
import 'package:quran_journey/widgets/verse_card.dart';

class HizbDetailsPage extends ConsumerStatefulWidget {
  final Hizb hizb;
  final List<Surah> surahs;
  const HizbDetailsPage({super.key, required this.hizb, required this.surahs});

  @override
  ConsumerState<HizbDetailsPage> createState() => _HizbDetailsPageState();
}

class _HizbDetailsPageState extends ConsumerState<HizbDetailsPage> {
  late double _fontSize;
  bool _wasCompleted = false;

  @override
  void initState() {
    super.initState();
    _fontSize = ref.read(settingsProvider).arabicFontSize;
    // Initialiser _wasCompleted à partir des données du provider (fraîches si possible)
    final surahs = ref.read(quranProvider).value ?? widget.surahs;
    _wasCompleted = _computeReadCount(surahs) == _computeTotalCount(surahs) &&
        _computeTotalCount(surahs) > 0;
  }

  /// Compte les versets lus du Hizb à partir de la liste de sourates fournie.
  int _computeReadCount(List<Surah> surahs) {
    int c = 0;
    for (int sn = widget.hizb.start.surah; sn <= widget.hizb.end.surah; sn++) {
      try {
        final surah = surahs.firstWhere((s) => s.surah == sn);
        for (final v in surah.verses) {
          if (v.verse == 0) continue;
          if (sn == widget.hizb.start.surah && v.verse < widget.hizb.start.verse) continue;
          if (sn == widget.hizb.end.surah   && v.verse > widget.hizb.end.verse)   continue;
          if (v.read) c++;
        }
      } catch (_) {}
    }
    return c;
  }

  /// Compte le nombre total de versets du Hizb (hors Basmala).
  int _computeTotalCount(List<Surah> surahs) {
    int c = 0;
    for (int sn = widget.hizb.start.surah; sn <= widget.hizb.end.surah; sn++) {
      try {
        final surah = surahs.firstWhere((s) => s.surah == sn);
        for (final v in surah.verses) {
          if (v.verse == 0) continue;
          if (sn == widget.hizb.start.surah && v.verse < widget.hizb.start.verse) continue;
          if (sn == widget.hizb.end.surah   && v.verse > widget.hizb.end.verse)   continue;
          c++;
        }
      } catch (_) {}
    }
    return c;
  }

  /// Caractères lus du Hizb (hors Basmala).
  int _computeReadChars(List<Surah> surahs) {
    int c = 0;
    for (int sn = widget.hizb.start.surah; sn <= widget.hizb.end.surah; sn++) {
      try {
        final surah = surahs.firstWhere((s) => s.surah == sn);
        for (final v in surah.verses) {
          if (v.verse == 0) continue;
          if (sn == widget.hizb.start.surah && v.verse < widget.hizb.start.verse) continue;
          if (sn == widget.hizb.end.surah && v.verse > widget.hizb.end.verse) continue;
          if (v.read) c += v.totalChars;
        }
      } catch (_) {}
    }
    return c;
  }

  /// Caractères totaux du Hizb (hors Basmala).
  int _computeTotalChars(List<Surah> surahs) {
    int c = 0;
    for (int sn = widget.hizb.start.surah; sn <= widget.hizb.end.surah; sn++) {
      try {
        final surah = surahs.firstWhere((s) => s.surah == sn);
        for (final v in surah.verses) {
          if (v.verse == 0) continue;
          if (sn == widget.hizb.start.surah && v.verse < widget.hizb.start.verse) continue;
          if (sn == widget.hizb.end.surah && v.verse > widget.hizb.end.verse) continue;
          c += v.totalChars;
        }
      } catch (_) {}
    }
    return c;
  }

  Future<void> _onVerseChanged() async {
    setState(() {});
    final surahs = ref.read(quranProvider).value ?? widget.surahs;
    final readCount = _computeReadCount(surahs);
    final total = _computeTotalCount(surahs);
    final nowCompleted = readCount == total && total > 0;
    if (nowCompleted && !_wasCompleted) {
      _wasCompleted = true;
      await ref.read(progressProvider.notifier).logHizbCompleted();
    }
  }

  Future<void> _unmarkAll() async {
    for (int sn = widget.hizb.start.surah; sn <= widget.hizb.end.surah; sn++) {
      try {
        final surah = widget.surahs.firstWhere((s) => s.surah == sn);
        final verses = surah.verses.where((v) {
          if (v.verse == 0) return false;
          if (sn == widget.hizb.start.surah && v.verse < widget.hizb.start.verse) return false;
          if (sn == widget.hizb.end.surah   && v.verse > widget.hizb.end.verse)   return false;
          return true;
        }).map((v) => v.verse).toList();
        await ref.read(progressProvider.notifier).unmarkVerses(sn, verses);
      } catch (_) {}
    }
    if (_wasCompleted) {
      await ref.read(progressProvider.notifier).unlogHizbCompleted();
      _wasCompleted = false;
    }
    await ref.read(quranProvider.notifier).reload();
    if (mounted) setState(() {});
  }

  /// Coche tous les versets restants du Hizb (ceux qui ne sont pas encore lus).
  Future<void> _markRemaining() async {
    // Utiliser les données fraîches du provider
    final surahs = ref.read(quranProvider).value ?? widget.surahs;

    for (int sn = widget.hizb.start.surah; sn <= widget.hizb.end.surah; sn++) {
      try {
        final surah = surahs.firstWhere((s) => s.surah == sn);
        final verses = surah.verses.where((v) {
          // if (v.verse == 0) return false;
          if (sn == widget.hizb.start.surah && v.verse < widget.hizb.start.verse) return false;
          if (sn == widget.hizb.end.surah   && v.verse > widget.hizb.end.verse)   return false;
          return !v.read;
        }).map((v) => v.verse).toList();

        if (verses.isNotEmpty) {
          await ref.read(progressProvider.notifier).markVersesAsRead(sn, verses);
        }
      } catch (_) {}
    }

    // Recharger les données du Coran pour mettre à jour les états `read`
    await ref.read(quranProvider.notifier).reload();

    // Vérifier si le Hizb est maintenant complété (avec les données fraîches)
    final freshSurahs = ref.read(quranProvider).value ?? widget.surahs;
    final readCount = _computeReadCount(freshSurahs);
    final total = _computeTotalCount(freshSurahs);
    final nowCompleted = readCount == total && total > 0;
    if (nowCompleted && !_wasCompleted) {
      _wasCompleted = true;
      await ref.read(progressProvider.notifier).logHizbCompleted();
    }

    if (mounted) setState(() {});
  }

  Future<void> _confirmMarkRemaining() async {
    final surahs = ref.read(quranProvider).value ?? widget.surahs;
    final remaining = _computeTotalCount(surahs) - _computeReadCount(surahs);
    if (remaining <= 0) return;

    final confirm = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A2E42),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Cocher les versets restants ?',
          style: TextStyle(
            fontFamily: 'CormorantGaramond',
            fontSize: 20,
            color: const Color(0xFFD4A84B),
          ),
        ),
        content: Text(
          'Vous allez cocher $remaining verset${remaining > 1 ? 's' : ''} restant${remaining > 1 ? 's' : ''} du Hizb ${widget.hizb.number}.\n\nConfirmez-vous les avoir lus ?',
          style: TextStyle(
            fontFamily: 'Nunito',
            fontSize: 14,
            color: Colors.white70,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Annuler',
              style: TextStyle(fontFamily: 'Nunito', color: Colors.white60),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD4A84B),
              foregroundColor: const Color(0xFF0D1B2A),
            ),
            child: Text(
              'Confirmer',
              style: TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      await _markRemaining();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Récupérer les données fraîches du provider (mise à jour automatique)
    final surahsAsync = ref.watch(quranProvider);
    final surahs = surahsAsync.value ?? widget.surahs;

    final readCount   = _computeReadCount(surahs);
    final total       = _computeTotalCount(surahs);
    final readChars   = _computeReadChars(surahs);
    final totalChars  = _computeTotalChars(surahs);
    final progress    = totalChars > 0 ? readChars / totalChars : 0.0;

    final items = <Widget>[];
    for (int sn = widget.hizb.start.surah; sn <= widget.hizb.end.surah; sn++) {
      try {
        final surah = surahs.firstWhere((s) => s.surah == sn);
        items.add(Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(children: [
            Container(width: 4, height: 20,
              decoration: BoxDecoration(
                color: const Color(0xFFD4A84B),
                borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 10),
            Text('Sourate ${surah.name}',
              style: TextStyle(fontFamily: 'CormorantGaramond',
                fontSize: 18, fontWeight: FontWeight.w600,
                color: const Color(0xFFD4A84B))),
          ]),
        ));
        for (final v in surah.verses) {
          if (sn == widget.hizb.start.surah && v.verse < widget.hizb.start.verse) continue;
          if (sn == widget.hizb.end.surah   && v.verse > widget.hizb.end.verse)   continue;
          items.add(Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: VerseCard(
              verse: v,
              surahNumber: surah.surah,
              fontSize: _fontSize,
              forceRead: v.verse == 0,
              onChanged: () => _onVerseChanged(),
            ),
          ));
        }
      } catch (_) {}
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0D1B2A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A2E42),
        title: Text('Hizb ${widget.hizb.number}',
          style: TextStyle(fontFamily: 'CormorantGaramond',
            fontSize: 22, fontWeight: FontWeight.w700,
            color: const Color(0xFFD4A84B))),
        iconTheme: const IconThemeData(color: Color(0xFFD4A84B)),
        elevation: 0,
      ),
      body: Column(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          color: const Color(0xFF1A2E42),
          child: Row(children: [
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$readCount / $total versets lus',
                  style: TextStyle(fontFamily: 'Nunito',
                    fontSize: 14, fontWeight: FontWeight.w600,
                    color: const Color(0xFFE8DCC8))),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: progress, minHeight: 5,
                    backgroundColor: const Color(0xFF243D56),
                    valueColor: AlwaysStoppedAnimation(
                      progress >= 1.0
                          ? const Color(0xFF3A9E8E)
                          : const Color(0xFFD4A84B)))),
              ],
            )),
            // Bouton "Cocher les versets restants"
            if (readCount >= 5 && readCount < total) ...[
              const SizedBox(width: 12),
              GestureDetector(
                onTap: _confirmMarkRemaining,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF243D56),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: const Color(0xFFD4A84B).withValues(alpha: 0.4))),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.check_circle_outline,
                      color: Color(0xFFD4A84B), size: 14),
                    const SizedBox(width: 4),
                    Text('Cocher les ${total - readCount} restants',
                      style: TextStyle(fontFamily: 'Nunito',
                        fontSize: 12, color: const Color(0xFFD4A84B),
                        fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
            ],
            // Bouton "Relire" (apparaît quand tout est lu)
            if (readCount == total && total > 0) ...[
              const SizedBox(width: 12),
              GestureDetector(
                onTap: _unmarkAll,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF243D56),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: const Color(0xFF3A9E8E).withValues(alpha: 0.4))),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.refresh_rounded,
                      color: Color(0xFF3A9E8E), size: 14),
                    const SizedBox(width: 4),
                    Text('Relire', style: TextStyle(fontFamily: 'Nunito',
                      fontSize: 12, color: const Color(0xFF3A9E8E),
                      fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
            ],
          ]),
        ),
        Expanded(child: Column(children: [
          Expanded(child: ListView(
            children: [...items, const SizedBox(height: 24)])),
          FontSizeBar(
            fontSize: _fontSize,
            onChanged: (val) {
              setState(() => _fontSize = val);
              final prefs = ref.read(sharedPrefsProvider);
              ref.read(settingsProvider.notifier).setFontSize(val, prefs);
            },
          ),
        ])),
      ]),
    );
  }
}