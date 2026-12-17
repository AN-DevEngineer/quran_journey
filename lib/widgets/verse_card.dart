import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_journey/models/verse.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:quran_journey/providers/quran_provider.dart';

class VerseCard extends ConsumerStatefulWidget {
  final Verse verse;
  final int surahNumber;
  final VoidCallback? onChanged;
  final double fontSize;
  final bool fromChallenge;
  final int? challengeStart;
  final int? challengeEnd;
  final String source;
  final bool forceRead;

  /// Si non null, on est en mode challenge et ce paramètre identifie le bloc.
  final int? blockId;

  /// État du verset dans le cadre du challenge (uniquement si blockId != null).
  /// Si null, on retombe sur verse.read.
  final bool? readInChallenge;

  /// Si non null, on est en mode objectif et ce paramètre identifie l'objectif.
  final int? goalId;

  /// État du verset dans la mémoire de l'objectif (uniquement si goalId != null).
  /// Si null, on retombe sur verse.read.
  final bool? readInGoal;

  const VerseCard({
    super.key,
    required this.verse,
    required this.surahNumber,
    this.onChanged,
    this.fontSize = 20.0,
    this.fromChallenge = false,
    this.challengeStart,
    this.challengeEnd,
    this.source = 'free',
    this.forceRead = false,
    this.blockId,
    this.readInChallenge,
    this.goalId,
    this.readInGoal,
  });

  @override
  ConsumerState<VerseCard> createState() => _VerseCardState();
}

class _VerseCardState extends ConsumerState<VerseCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 200));
    _scale = Tween<double>(begin: 1.0, end: 0.96)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _toggleRead() async {
    if (widget.forceRead) return;

    _ctrl.forward().then((_) => _ctrl.reverse());

    if (widget.goalId != null) {
      // Mode objectif : on utilise toggleInGoal
      final newValue = await ref.read(progressProvider.notifier).toggleInGoal(
            widget.goalId!,
            widget.surahNumber,
            widget.verse.verse,
          );
      ref.read(quranProvider.notifier).updateVerse(
        widget.surahNumber, widget.verse.verse, newValue,
      );
    } else if (widget.blockId != null) {
      // Mode challenge : on utilise toggleInChallenge
      final newValue = await ref.read(progressProvider.notifier).toggleInChallenge(
            widget.blockId!,
            widget.surahNumber,
            widget.verse.verse,
          );
      ref.read(quranProvider.notifier).updateVerse(
        widget.surahNumber, widget.verse.verse, newValue,
      );
    } else {
      // Mode lecture libre : comportement actuel
      final src = widget.fromChallenge ? 'challenge' : widget.source;
      await ref.read(progressProvider.notifier).toggle(
            widget.surahNumber,
            widget.verse.verse,
            source: src,
          );
      ref.read(quranProvider.notifier).updateVerse(
            widget.surahNumber,
            widget.verse.verse,
            !widget.verse.read,
          );
    }

    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    // En mode challenge, l'affichage dépend de readInChallenge.
    // Sinon, on utilise verse.read (ou forceRead pour la Basmala).
    final bool isRead = widget.forceRead
      ? true
      : (widget.goalId != null && widget.readInGoal != null
          ? widget.readInGoal!
          : (widget.blockId != null && widget.readInChallenge != null
              ? widget.readInChallenge!
              : widget.verse.read));

    return ScaleTransition(
      scale: _scale,
      child: GestureDetector(
        onTap: _toggleRead,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          margin: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: isRead
                ? const Color(0xFF2D7D6F).withValues(alpha: 0.15)
                : const Color(0xFF1A2E42),
            border: Border.all(
              color: isRead
                  ? const Color(0xFF3A9E8E).withValues(alpha: 0.5)
                  : const Color(0xFF243D56),
              width: 1.5,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36, height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isRead ? const Color(0xFF2D7D6F) : const Color(0xFF9C7A2E).withValues(alpha: 0.3),
                    border: Border.all(color: isRead ? const Color(0xFF3A9E8E) : const Color(0xFFD4A84B).withValues(alpha: 0.4)),
                  ),
                  child: Center(child: Text('${widget.verse.verse}',
                      style: TextStyle(fontFamily: 'Nunito',fontSize: 12, fontWeight: FontWeight.w700,
                          color: isRead ? Colors.white : const Color(0xFFD4A84B)))),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(widget.verse.text,
                    textAlign: TextAlign.justify,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(fontFamily: 'Amiri',fontSize: widget.fontSize, height: 1.8,
                        color: isRead ? const Color(0xFFE8DCC8).withValues(alpha: 0.7) : const Color(0xFFE8DCC8)))),
                const SizedBox(width: 12),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: isRead
                      ? const Icon(Icons.check_circle_rounded, color: Color(0xFF3A9E8E), size: 22, key: ValueKey('checked'))
                      : Icon(Icons.circle_outlined, color: const Color(0xFF8A9BAD).withValues(alpha: 0.5), size: 22, key: const ValueKey('unchecked')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}