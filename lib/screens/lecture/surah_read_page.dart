import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quran_journey/models/hizb.dart';
import 'package:quran_journey/models/juz.dart';
import 'package:quran_journey/models/surah.dart';
import 'package:quran_journey/models/verse.dart';
import 'package:quran_journey/providers/challenge_provider.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:quran_journey/providers/quran_provider.dart';
import 'package:quran_journey/providers/settings_provider.dart';
import 'package:quran_journey/utils/challenge_service.dart';
import 'package:quran_journey/widgets/font_size_bar.dart';
import 'package:quran_journey/widgets/verse_card.dart';

class SurahReadPage extends ConsumerStatefulWidget {
  final Surah surah;
  final int? scrollToVerse;
  final bool fromChallenge;
  final int? challengeStart;
  final int? challengeEnd;

  const SurahReadPage({
    super.key,
    required this.surah,
    this.scrollToVerse,
    this.fromChallenge = false,
    this.challengeStart,
    this.challengeEnd,
  });

  @override
  ConsumerState<SurahReadPage> createState() => _SurahReadPageState();
}

class _SurahReadPageState extends ConsumerState<SurahReadPage> {
  late final int surahNumber;
  late final int? scrollToVerse;
  late final bool fromChallenge;
  late final int? challengeStart;
  late final int? challengeEnd;

  late double _fontSize;
  late Future<_MarkerData> _futureMarkers;
  final ScrollController _scrollController = ScrollController();
  bool _wasCompleted = false;
  bool _hasScrolledToVerse = false;
  bool _showFullSurah = false;

  // ── Mode challenge ────────────────────────────────────────────────
  int? _blockId;
  Set<String> _readInChallenge = {};
  bool _challengeInitStarted = false;
  bool _challengeInitDone = false;

  @override
  void initState() {
    super.initState();
    surahNumber = widget.surah.surah;
    scrollToVerse = widget.scrollToVerse;
    fromChallenge = widget.fromChallenge;
    challengeStart = widget.challengeStart;
    challengeEnd = widget.challengeEnd;

    if (!fromChallenge) _challengeInitDone = true;

    _fontSize = ref.read(settingsProvider).arabicFontSize;
    _futureMarkers = _loadMarkers();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<_MarkerData> _loadMarkers() async {
    final juzHizb = await ref.read(juzHizbProvider.future);
    return _MarkerData(juzHizb.juzList, juzHizb.hizbList);
  }

  // ── Initialisation du mode challenge ──────────────────────────────

  Future<void> _initChallengeMode(List<Surah> surahs) async {
    try {
      final service = ChallengeService();
      await service.init();

      final blockId = await service.activeBlockId;
      if (blockId == null) {
        if (mounted) setState(() => _challengeInitDone = true);
        return;
      }

      final readSet = await service.getReadVersesForBlock(blockId);

      final surah = surahs.firstWhere(
        (s) => s.surah == surahNumber,
        orElse: () => widget.surah,
      );

      // Identifier les versets à décocher : présents dans verse_progress (lus
      // en lecture libre) mais pas dans challenge_verse_reads.
      final versesToUncheck = <int>[];
      for (final v in surah.verses) {
        if (v.verse == 0) continue;
        if (challengeStart != null && v.verse < challengeStart!) continue;
        if (challengeEnd != null && v.verse > challengeEnd!) continue;
        final key = '${surahNumber}_${v.verse}';
        if (!readSet.contains(key) && v.read) {
          versesToUncheck.add(v.verse);
        }
      }

      if (versesToUncheck.isNotEmpty) {
        await ref
            .read(progressProvider.notifier)
            .unmarkVerses(surahNumber, versesToUncheck);
        await ref.read(quranProvider.notifier).reload();
      }

      if (mounted) {
        setState(() {
          _blockId = blockId;
          _readInChallenge = readSet;
          _challengeInitDone = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _challengeInitDone = true);
    }
  }

  Future<void> _refreshReadSet() async {
    if (_blockId == null) return;
    final service = ChallengeService();
    final readSet = await service.getReadVersesForBlock(_blockId!);
    if (mounted) {
      setState(() => _readInChallenge = readSet);
    }
  }

  // ── Logique de complétion ─────────────────────────────────────────

  bool get _isBlockMode => fromChallenge && !_showFullSurah;

  bool get _isBlockComplete {
    if (!fromChallenge || _blockId == null) return false;
    if (challengeStart == null || challengeEnd == null) return false;
    final total = challengeEnd! - challengeStart! + 1;
    return _readInChallenge.length >= total;
  }

  bool _isSurahCompleteInFreeMode(Surah surah) {
    if (fromChallenge) return false;
    return surah.isCompleted;
  }

  // ── Affichage ─────────────────────────────────────────────────────

  List<Verse> _getDisplayVerses(Surah surah) {
    if (fromChallenge && !_showFullSurah && challengeStart != null && challengeEnd != null) {
      final blockVerses = surah.verses
          .where((v) => v.verse >= challengeStart! && v.verse <= challengeEnd!)
          .toList();

      final hasBasmala = surah.verses.any((v) => v.verse == 0);
      final includeBasmala = hasBasmala && challengeStart! <= 1 && surah.surah != 9;

      if (includeBasmala) {
        final basmala = surah.verses.firstWhere((v) => v.verse == 0);
        return [basmala, ...blockVerses];
      }
      return blockVerses;
    }
    return surah.verses;
  }

  int _getDisplayTotal(Surah surah) {
    return _getDisplayVerses(surah).where((v) => v.verse > 0).length;
  }

  int _getDisplayRead(Surah surah) {
    if (_isBlockMode && _blockId != null) {
      // En mode challenge, on compte les versets cochés DANS le challenge.
      return _readInChallenge.length;
    }
    return _getDisplayVerses(surah).where((v) => v.verse > 0 && v.read).length;
  }

  /// Caractères lus parmi les versets affichés.
  int _getDisplayReadChars(Surah surah) {
    final verses = _getDisplayVerses(surah);
    int c = 0;
    for (final v in verses) {
      if (v.verse == 0) continue;
      if (_isBlockMode && _blockId != null) {
        final key = '${surahNumber}_${v.verse}';
        if (_readInChallenge.contains(key)) c += v.totalChars;
      } else {
        if (v.read) c += v.totalChars;
      }
    }
    return c;
  }

  /// Caractères totaux parmi les versets affichés.
  int _getDisplayTotalChars(Surah surah) {
    final verses = _getDisplayVerses(surah);
    int c = 0;
    for (final v in verses) {
      if (v.verse == 0) continue;
      c += v.totalChars;
    }
    return c;
  }

  List<int> _getDisplayUnreadVerses(Surah surah) {
    final verses = _getDisplayVerses(surah);
    return verses.where((v) => v.verse > 0 && !v.read).map((v) => v.verse).toList();
  }

  /// Versets du bloc challenge non encore cochés dans le challenge.
  List<int> _getUnreadInChallenge(Surah surah) {
    if (challengeStart == null || challengeEnd == null) return [];
    final result = <int>[];
    for (final v in surah.verses) {
      if (v.verse == 0) continue;
      if (v.verse < challengeStart!) continue;
      if (v.verse > challengeEnd!) continue;
      final key = '${surahNumber}_${v.verse}';
      if (!_readInChallenge.contains(key)) {
        result.add(v.verse);
      }
    }
    return result;
  }

  void _maybeScrollToVerse(Surah currentSurah) {
    if (_hasScrolledToVerse) return;
    if (scrollToVerse == null) return;
    if (!_scrollController.hasClients) return;

    final displayVerses = _getDisplayVerses(currentSurah);
    final contains = displayVerses.any((v) => v.verse == scrollToVerse);
    if (!contains) return;

    _hasScrolledToVerse = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      double offset = 16.0;
      for (final v in displayVerses) {
        if (v.verse == scrollToVerse) break;
        offset += 110.0;
      }
      _scrollController.animateTo(
        offset.clamp(0.0, _scrollController.position.maxScrollExtent),
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _showCompletionDialog(BuildContext context) async {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: const Color(0xFF1A2E42),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: const Color(0xFFD4A84B).withValues(alpha: 0.4),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'بَارَكَ اللَّهُ فِيكَ',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 26,
                  color: const Color(0xFFD4A84B),
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Challenge relevé !',
                style: TextStyle(
                  fontFamily: 'CormorantGaramond',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFE8DCC8),
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD4A84B),
                  foregroundColor: const Color(0xFF0D1B2A),
                  padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'Alhamdulillah',
                  style: TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmMarkRemaining(BuildContext context, Surah surah) async {
    final remainingVerses = _getDisplayUnreadVerses(surah);
    if (remainingVerses.isEmpty) return;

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
          'Vous allez cocher ${remainingVerses.length} verset${remainingVerses.length > 1 ? 's' : ''} restant${remainingVerses.length > 1 ? 's' : ''} de la sourate ${surah.name}.\n\nConfirmez-vous les avoir lus ?',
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

    if (confirm == true && context.mounted) {
      await ref
          .read(progressProvider.notifier)
          .markVersesAsRead(surah.surah, remainingVerses);
      await ref.read(quranProvider.notifier).reload();
      if (mounted) setState(() {});
    }
  }

  Future<void> _confirmMarkRemainingInChallenge(BuildContext context, Surah surah) async {
    if (_blockId == null) return;
    final remaining = _getUnreadInChallenge(surah);
    if (remaining.isEmpty) return;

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
          'Vous allez cocher ${remaining.length} verset${remaining.length > 1 ? 's' : ''} restant${remaining.length > 1 ? 's' : ''} de ce bloc.\n\nConfirmez-vous les avoir lus ?',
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
      await ref
          .read(progressProvider.notifier)
          .markVersesAsReadInChallenge(_blockId!, surahNumber, remaining);
      await _refreshReadSet();
      // La détection de complétion se fera automatiquement au prochain build.
    }
  }

  @override
  Widget build(BuildContext context) {
    final surahAsync = ref.watch(quranProvider);

    return surahAsync.when(
      data: (surahs) {
        final currentSurah = surahs.firstWhere(
          (s) => s.surah == surahNumber,
          orElse: () => widget.surah,
        );

        // Initialisation du mode challenge (une seule fois)
        if (fromChallenge && !_challengeInitStarted) {
          _challengeInitStarted = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _initChallengeMode(surahs);
          });
        }

        // Attente de l'initialisation du mode challenge
        if (fromChallenge && !_challengeInitDone) {
          return const Scaffold(
            backgroundColor: Color(0xFF0D1B2A),
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // Détection de complétion
        final bool isCompletedNow;
        if (fromChallenge) {
          isCompletedNow = _isBlockComplete;
        } else {
          isCompletedNow = _isSurahCompleteInFreeMode(currentSurah);
        }

        if (!_wasCompleted && isCompletedNow) {
          _wasCompleted = true;
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            if (fromChallenge) {
              await ref.read(challengeProvider.notifier).markCompleted(
                    currentSurah.surah,
                    currentSurah.totalVerses,
                  );
              if (context.mounted) {
                await _showCompletionDialog(context);
                if (context.mounted) context.pop(true);
              }
            } else {
              await ref
                  .read(progressProvider.notifier)
                  .logSurahCompleted(currentSurah.surah);
            }
          });
        }

        _maybeScrollToVerse(currentSurah);

        return _buildContent(currentSurah);
      },
      loading: () => const Scaffold(
        backgroundColor: Color(0xFF0D1B2A),
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (err, st) => Scaffold(
        backgroundColor: const Color(0xFF0D1B2A),
        body: Center(child: Text('Erreur : $err')),
      ),
    );
  }

  Widget _buildContent(Surah currentSurah) {
    final displayTotal      = _getDisplayTotal(currentSurah);       // versets (texte)
    final displayRead       = _getDisplayRead(currentSurah);        // versets (texte)
    final displayTotalChars = _getDisplayTotalChars(currentSurah);  // caractères (jauge)
    final displayReadChars  = _getDisplayReadChars(currentSurah);   // caractères (jauge)
    final progress = displayTotalChars > 0
        ? displayReadChars / displayTotalChars
        : 0.0;

    final isBlockMode = _isBlockMode;

    return Scaffold(
      backgroundColor: const Color(0xFF0D1B2A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A2E42),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              currentSurah.name,
              style: TextStyle(
                fontFamily: 'CormorantGaramond',
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFD4A84B),
              ),
            ),
            Text(
              isBlockMode
                  ? 'Versets $challengeStart à $challengeEnd  ·  $displayRead/$displayTotal lus'
                  : 'Sourate ${currentSurah.surah}  ·  $displayRead/$displayTotal lus',
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 11,
                color: const Color(0xFF8A9BAD),
              ),
            ),
          ],
        ),
        iconTheme: const IconThemeData(color: Color(0xFFD4A84B)),
        elevation: 0,
        actions: [
          if (fromChallenge)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _showFullSurah = !_showFullSurah;
                    _hasScrolledToVerse = false;
                  });
                  _scrollController.animateTo(
                    0,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOut,
                  );
                },
                icon: Icon(
                  _showFullSurah
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  size: 18,
                  color: const Color(0xFFD4A84B),
                ),
                label: Text(
                  _showFullSurah ? 'Voir le bloc' : 'Voir tout',
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12,
                    color: const Color(0xFFD4A84B),
                  ),
                ),
              ),
            ),

          // Bouton "Cocher les restants" en mode challenge
          if (isBlockMode && _blockId != null && _readInChallenge.length >= 5)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                onPressed: () => _confirmMarkRemainingInChallenge(context, currentSurah),
                icon: const Icon(Icons.check_circle_outline,
                    size: 18, color: Color(0xFFD4A84B)),
                label: Text(
                  'Cocher les restants',
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12,
                    color: const Color(0xFFD4A84B),
                  ),
                ),
              ),
            ),
            
          // Bouton "Cocher les restants" uniquement en lecture libre
          if (!fromChallenge && displayRead >= 1 && displayRead < displayTotal)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                onPressed: () => _confirmMarkRemaining(context, currentSurah),
                icon: const Icon(Icons.check_circle_outline,
                    size: 18, color: Color(0xFFD4A84B)),
                label: Text(
                  'Cocher les ${displayTotal - displayRead} restants',
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12,
                    color: const Color(0xFFD4A84B),
                  ),
                ),
              ),
            ),
          // Bouton "Relire" en lecture libre uniquement
          if (!fromChallenge && currentSurah.isCompleted)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton.icon(
                onPressed: () async {
                  await ref.read(progressProvider.notifier).unmarkVerses(
                        currentSurah.surah,
                        currentSurah.trackableVerses.map((v) => v.verse).toList(),
                      );
                  await ref
                      .read(progressProvider.notifier)
                      .clearSurahCompleted(currentSurah.surah);
                  await ref.read(quranProvider.notifier).reload();
                  if (mounted) {
                    setState(() {
                      _wasCompleted = false;
                    });
                  }
                },
                icon: const Icon(
                  Icons.refresh_rounded,
                  size: 18,
                  color: Color(0xFF3A9E8E),
                ),
                label: Text(
                  'Relire',
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 13,
                    color: const Color(0xFF3A9E8E),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 3,
            backgroundColor: const Color(0xFF243D56),
            valueColor: AlwaysStoppedAnimation(
              progress >= 1.0
                  ? const Color(0xFF3A9E8E)
                  : const Color(0xFFD4A84B),
            ),
          ),
        ),
      ),
      body: FutureBuilder<_MarkerData>(
        future: _futureMarkers,
        builder: (ctx, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final markerData = snapshot.data!;

          final displayVerses = _getDisplayVerses(currentSurah);
          final items = <Widget>[];
          for (final v in displayVerses) {
            if (v.verse > 0) {
              final label = _getSeparatorLabel(v.verse, markerData);
              if (label != null) {
                items.add(_Separator(label: label));
              }
            }

            final key = '${currentSurah.surah}_${v.verse}';
            final readInChallenge = isBlockMode
                ? _readInChallenge.contains(key)
                : null;

            items.add(
              VerseCard(
                verse: v,
                surahNumber: currentSurah.surah,
                fontSize: _fontSize,
                forceRead: v.verse == 0,
                fromChallenge: fromChallenge,
                challengeStart: challengeStart,
                challengeEnd: challengeEnd,
                blockId: isBlockMode ? _blockId : null,
                readInChallenge: readInChallenge,
                onChanged: () async {
                  if (isBlockMode) {
                    await _refreshReadSet();
                  } else {
                    setState(() {});
                  }
                },
              ),
            );
          }

          return Column(
            children: [
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  itemCount: items.length,
                  itemBuilder: (_, i) => items[i],
                ),
              ),
              FontSizeBar(
                fontSize: _fontSize,
                onChanged: (val) {
                  setState(() => _fontSize = val);
                  final prefs = ref.read(sharedPrefsProvider);
                  ref.read(settingsProvider.notifier).setFontSize(val, prefs);
                },
              ),
            ],
          );
        },
      ),
    );
  }

  String? _getSeparatorLabel(int verseNumber, _MarkerData data) {
    final parts = <String>[];
    for (final j in data.juzList) {
      if (j.start.surah == surahNumber && j.start.verse == verseNumber) {
        parts.add('Juz ${j.number}');
      }
    }
    for (final h in data.hizbList) {
      if (h.start.surah == surahNumber && h.start.verse == verseNumber) {
        parts.add('Hizb ${h.number}');
      }
    }
    return parts.isEmpty ? null : parts.join('  ·  ');
  }
}

// ============================================================================
// Classes auxiliaires
// ============================================================================

class _MarkerData {
  final List<Juz> juzList;
  final List<Hizb> hizbList;
  _MarkerData(this.juzList, this.hizbList);
}

class _Separator extends StatelessWidget {
  final String label;
  const _Separator({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Divider(
              color: const Color(0xFFD4A84B).withValues(alpha: 0.3),
              height: 1,
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFD4A84B).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFFD4A84B).withValues(alpha: 0.35),
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFD4A84B),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Divider(
              color: const Color(0xFFD4A84B).withValues(alpha: 0.3),
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}