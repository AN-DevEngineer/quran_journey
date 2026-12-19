import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_journey/providers/resume_refresh_provider.dart';

/// Enveloppe l'app et déclenche le rafraîchissement quand elle revient au
/// premier plan (voir ResumeRefresher).
class ResumeObserver extends ConsumerStatefulWidget {
  final Widget child;
  const ResumeObserver({super.key, required this.child});

  @override
  ConsumerState<ResumeObserver> createState() => _ResumeObserverState();
}

class _ResumeObserverState extends ConsumerState<ResumeObserver>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Crée le rafraîchisseur maintenant : il mémorise le jour du lancement.
    ref.read(resumeRefresherProvider);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(resumeRefresherProvider).onResume());
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
