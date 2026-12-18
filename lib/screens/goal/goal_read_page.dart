// goal_read_page.dart
//
// Lecture de l'extrait du jour d'un objectif. L'extrait peut couvrir plusieurs
// sourates, d'où cette page dédiée (SurahReadPage ne lit qu'une sourate).
//
// Le cochage fonctionne comme celui des challenges :
//  - chaque verset coché est enregistré dans la mémoire de l'objectif, dans
//    verse_progress et dans reading_log (un verset compte une fois par jour) ;
//  - à l'ouverture, les versets de l'extrait déjà cochés en lecture libre mais
//    absents de la mémoire de l'objectif sont décochés (dans verse_progress,
//    jamais dans le journal) : l'extrait se lit comme une vraie relecture.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_journey/models/goal.dart';
import 'package:quran_journey/models/surah.dart';
import 'package:quran_journey/models/verse.dart';
import 'package:quran_journey/providers/goal_provider.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:quran_journey/providers/quran_provider.dart';
import 'package:quran_journey/providers/settings_provider.dart';
import 'package:quran_journey/utils/goal_format.dart';
import 'package:quran_journey/utils/goal_planner.dart';
import 'package:quran_journey/widgets/font_size_bar.dart';
import 'package:quran_journey/widgets/verse_card.dart';

const _night = Color(0xFF0D1B2A);
const _card = Color(0xFF1A2E42);
const _border = Color(0xFF243D56);
const _gold = Color(0xFFD4A84B);
const _text = Color(0xFFE8DCC8);
const _muted = Color(0xFF8A9BAD);
const _green = Color(0xFF3A9E8E);

String _today() => DateTime.now().toIso8601String().substring(0, 10);

class GoalReadPage extends ConsumerStatefulWidget {
  const GoalReadPage({super.key});

  @override
  ConsumerState<GoalReadPage> createState() => _GoalReadPageState();
}

class _GoalReadPageState extends ConsumerState<GoalReadPage> {
  final ScrollController _scroll = ScrollController();
  late double _fontSize;

  /// Versets déjà « préparés » dans cette session (décochés s'ils étaient lus
  /// en lecture libre). Quand l'extrait grandit (« Lire la suite »), seuls les
  /// nouveaux versets sont préparés.
  final Set<String> _prepared = {};
  bool _preparing = false;
  bool _scrolled = false;

  /// Premier verset de l'extrait affiché : quand il change (« Lire la suite »),
  /// la page repart du haut sur le nouvel extrait.
  String? _extractSignature;

  @override
  void initState() {
    super.initState();
    _fontSize = ref.read(settingsProvider).arabicFontSize;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  List<GoalVerse> _toPrepare(GoalState s) =>
      s.extract.verses.where((v) => !_prepared.contains(v.key)).toList();

  /// Décoche, dans verse_progress, les versets de l'extrait lus en lecture
  /// libre mais absents de la mémoire de l'objectif (comme _initChallengeMode).
  Future<void> _prepare(
      GoalState state, List<Surah> surahs, List<GoalVerse> pending) async {
    try {
      final bySurah = {for (final s in surahs) s.surah: s};
      final toUncheck = <int, List<int>>{};
      for (final gv in pending) {
        final surah = bySurah[gv.surah];
        if (surah == null) continue;
        for (final v in surah.verses) {
          if (v.verse == gv.verse &&
              v.read &&
              !state.readKeys.contains(gv.key)) {
            toUncheck.putIfAbsent(gv.surah, () => []).add(gv.verse);
          }
        }
      }

      final progress = ref.read(progressProvider.notifier);
      for (final entry in toUncheck.entries) {
        await progress.unmarkVerses(entry.key, entry.value);
      }
      if (toUncheck.isNotEmpty) {
        await ref.read(quranProvider.notifier).reload();
      }
    } finally {
      _prepared.addAll(pending.map((v) => v.key));
      if (mounted) setState(() => _preparing = false);
    }
  }

  Future<void> _confirmMarkRemaining(
      BuildContext context, Goal goal, List<GoalVerse> unread) async {
    if (unread.isEmpty) return;
    final n = unread.length;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Cocher les versets restants ?',
          style: TextStyle(
              fontFamily: 'CormorantGaramond', fontSize: 20, color: _gold),
        ),
        content: Text(
          'Tu vas cocher $n verset${n > 1 ? 's' : ''} restant${n > 1 ? 's' : ''} '
          'de l\'extrait.\n\nConfirmes-tu les avoir lus ?',
          style: const TextStyle(
              fontFamily: 'Nunito', fontSize: 14, color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler',
                style: TextStyle(fontFamily: 'Nunito', color: Colors.white60)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: _gold, foregroundColor: _night),
            child: const Text('Confirmer',
                style: TextStyle(
                    fontFamily: 'Nunito', fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    final bySurah = <int, List<int>>{};
    for (final v in unread) {
      bySurah.putIfAbsent(v.surah, () => []).add(v.verse);
    }
    final progress = ref.read(progressProvider.notifier);
    for (final entry in bySurah.entries) {
      await progress.markVersesAsReadInGoal(goal.id!, entry.key, entry.value);
    }
    // Remet à jour les drapeaux « lu » en mémoire (écrans de progression).
    await ref.read(quranProvider.notifier).reload();
  }

  Future<void> _readMore(BuildContext context) async {
    final extended = await ref.read(goalProvider.notifier).extendTodayExtract();
    if (!extended && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Il n\'y a rien de plus à lire.')),
      );
    }
  }

  void _scrollToFirstUnread(double? offset) {
    if (_scrolled || offset == null) return;
    _scrolled = true;
    if (offset < 250) return; // déjà tout en haut ou presque
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        (offset - 40).clamp(0.0, _scroll.position.maxScrollExtent),
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    // `.value` : la dernière donnée connue reste affichée pendant un
    // rechargement (pas de clignotement à chaque verset coché).
    final goalAsync = ref.watch(goalProvider);
    final goalState = goalAsync.value;
    final surahs = ref.watch(quranProvider).value;

    if (goalState == null || surahs == null) {
      return Scaffold(
        backgroundColor: _night,
        appBar: _simpleAppBar(),
        body: goalAsync.hasError
            ? Center(child: Text('Erreur : ${goalAsync.error}'))
            : const Center(child: CircularProgressIndicator(color: _gold)),
      );
    }

    if (!goalState.hasActiveGoal) {
      return _NoGoalView(history: goalState.history, appBar: _simpleAppBar());
    }

    // Préparation des versets (décochage des versets lus en lecture libre).
    if (!_preparing) {
      final pending = _toPrepare(goalState);
      if (pending.isNotEmpty) {
        _preparing = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _prepare(goalState, surahs, pending);
        });
      }
    }
    if (_preparing || _toPrepare(goalState).isNotEmpty) {
      return Scaffold(
        backgroundColor: _night,
        appBar: _simpleAppBar(),
        body: const Center(child: CircularProgressIndicator(color: _gold)),
      );
    }

    return _buildContent(context, goalState, surahs);
  }

  AppBar _simpleAppBar() => AppBar(
        backgroundColor: _card,
        iconTheme: const IconThemeData(color: _gold),
        elevation: 0,
        title: const Text(
          'Extrait du jour',
          style: TextStyle(
              fontFamily: 'CormorantGaramond',
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: _gold),
        ),
      );

  Widget _buildContent(
      BuildContext context, GoalState state, List<Surah> surahs) {
    final goal = state.goal!;
    final extract = state.extract;
    final readKeys = state.readKeys;
    final done = state.isExtractDone;

    final readCount = extract.verses.where((v) => readKeys.contains(v.key)).length;
    final unread =
        extract.verses.where((v) => !readKeys.contains(v.key)).toList();
    final readChars = extract.verses
        .where((v) => readKeys.contains(v.key))
        .fold<int>(0, (sum, v) => sum + v.chars);
    final progress = extract.chars > 0 ? readChars / extract.chars : 0.0;

    // ── Les versets à afficher, sourate par sourate ──
    final bySurah = {for (final s in surahs) s.surah: s};
    final items = <Widget>[];
    double offset = 16;
    double? firstUnreadOffset;

    for (final seg in extract.segments) {
      final surah = bySurah[seg.surah];
      if (surah == null) continue;

      items.add(_SurahHeader(name: surah.name, number: surah.surah));
      offset += 64;

      // Début de sourate : on montre la Basmala, comme dans la lecture libre.
      if (seg.startVerse == 1) {
        for (final v in surah.verses) {
          if (v.verse == 0) {
            items.add(VerseCard(
              verse: v,
              surahNumber: surah.surah,
              fontSize: _fontSize,
              forceRead: true,
            ));
            offset += 110;
          }
        }
      }

      for (final Verse v in surah.verses) {
        if (v.verse < seg.startVerse || v.verse > seg.endVerse) continue;
        final isRead = readKeys.contains('${surah.surah}_${v.verse}');
        if (!isRead) firstUnreadOffset ??= offset;
        items.add(VerseCard(
          key: ValueKey('goal-verse-${surah.surah}_${v.verse}'),
          verse: v,
          surahNumber: surah.surah,
          fontSize: _fontSize,
          goalId: goal.id,
          readInGoal: isRead,
        ));
        offset += 110;
      }
    }

    final signature = extract.first?.key;
    if (signature != _extractSignature) {
      final isFirstDisplay = _extractSignature == null;
      _extractSignature = signature;
      if (!isFirstDisplay) {
        _scrolled = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) _scroll.jumpTo(0);
        });
      }
    }
    _scrollToFirstUnread(firstUnreadOffset);

    return Scaffold(
      backgroundColor: _night,
      appBar: AppBar(
        backgroundColor: _card,
        iconTheme: const IconThemeData(color: _gold),
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Extrait du jour',
              style: TextStyle(
                  fontFamily: 'CormorantGaramond',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: _gold),
            ),
            Text(
              '$readCount/${extract.length} versets lus',
              style: const TextStyle(
                  fontFamily: 'Nunito', fontSize: 11, color: _muted),
            ),
          ],
        ),
        actions: [
          if (readCount >= 1 && unread.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                onPressed: () => _confirmMarkRemaining(context, goal, unread),
                icon: const Icon(Icons.check_circle_outline,
                    size: 18, color: _gold),
                label: Text(
                  'Cocher les ${unread.length} restants',
                  style: const TextStyle(
                      fontFamily: 'Nunito', fontSize: 12, color: _gold),
                ),
              ),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 3,
            backgroundColor: _border,
            valueColor: AlwaysStoppedAnimation(done ? _green : _gold),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              itemCount: items.length,
              itemBuilder: (_, i) => items[i],
            ),
          ),
          if (done) _DonePanel(onMore: () => _readMore(context)),
          FontSizeBar(
            fontSize: _fontSize,
            onChanged: (val) {
              setState(() => _fontSize = val);
              final prefs = ref.read(sharedPrefsProvider);
              ref.read(settingsProvider.notifier).setFontSize(val, prefs);
            },
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Éléments de la page
// ─────────────────────────────────────────────────────────────────────────

class _SurahHeader extends StatelessWidget {
  final String name;
  final int number;
  const _SurahHeader({required this.name, required this.number});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        child: Column(
          children: [
            Text(
              name,
              style: const TextStyle(
                  fontFamily: 'CormorantGaramond',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: _gold),
            ),
            Text(
              'Sourate $number',
              style: const TextStyle(
                  fontFamily: 'Nunito', fontSize: 11, color: _muted),
            ),
          ],
        ),
      );
}

/// Bandeau affiché quand tout l'extrait du jour est lu.
class _DonePanel extends StatelessWidget {
  final VoidCallback onMore;
  const _DonePanel({required this.onMore});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: _green.withValues(alpha: 0.12),
          border: Border(
            top: BorderSide(color: _green.withValues(alpha: 0.45)),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Row(
              children: [
                Icon(Icons.check_circle_rounded, color: _green, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Extrait du jour terminé, Alhamdulillah !',
                    style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: _green),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => context.go('/goal'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _text,
                      side: const BorderSide(color: _border),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Retour',
                        style: TextStyle(
                            fontFamily: 'Nunito', fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: onMore,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _green,
                      foregroundColor: _night,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Lire la suite',
                        style: TextStyle(
                            fontFamily: 'Nunito', fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
}

/// Aucun objectif en cours : soit il vient d'être terminé, soit il n'y en a pas.
class _NoGoalView extends StatelessWidget {
  final List<Goal> history;
  final AppBar appBar;
  const _NoGoalView({required this.history, required this.appBar});

  @override
  Widget build(BuildContext context) {
    final justCompleted = history.isNotEmpty &&
            history.first.status == GoalStatus.completed &&
            history.first.closedDate == _today()
        ? history.first
        : null;

    return Scaffold(
      backgroundColor: _night,
      appBar: appBar,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                justCompleted != null
                    ? Icons.emoji_events_rounded
                    : Icons.flag_outlined,
                color: justCompleted != null ? _green : _muted,
                size: 56,
              ),
              const SizedBox(height: 16),
              Text(
                justCompleted != null
                    ? 'Objectif terminé, Alhamdulillah !'
                    : 'Aucun objectif en cours',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: justCompleted != null ? _green : _text),
              ),
              if (justCompleted != null) ...[
                const SizedBox(height: 6),
                Text(
                  GoalFormat.juzLabel(justCompleted.juz),
                  style: const TextStyle(
                      fontFamily: 'Nunito', fontSize: 13, color: _muted),
                ),
              ],
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => context.go('/goal'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: _night,
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Retour à l\'objectif',
                    style: TextStyle(
                        fontFamily: 'Nunito', fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
