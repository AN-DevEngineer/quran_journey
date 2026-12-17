import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

class MainShell extends StatelessWidget {
  final Widget child;
  const MainShell({super.key, required this.child});

  int _locationToIndex(BuildContext context) {
    final loc = GoRouterState.of(context).uri.toString();
    if (loc.startsWith('/lecture')) return 0;
    if (loc.startsWith('/challenges')) return 1;
    if (loc.startsWith('/goal')) return 2;
    if (loc.startsWith('/stats')) return 3;
    if (loc.startsWith('/about')) return 4;
    return 0;
  }

  void _onTap(BuildContext context, int index) {
    switch (index) {
      case 0: context.go('/lecture'); break;
      case 1: context.go('/challenges'); break;
      case 2: context.go('/goal'); break;
      case 3: context.go('/stats'); break;
      case 4: context.go('/about'); break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = _locationToIndex(context);
    final loc = GoRouterState.of(context).uri.path;
    final hideBar = loc.startsWith('/lecture/') || loc.startsWith('/challenges/order') || loc.startsWith('/goal/read');

    return Scaffold(
      backgroundColor: const Color(0xFF0D1B2A),
      body: child,
      bottomNavigationBar: hideBar ? null : Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0xFF1A2E42), width: 1)),
        ),
        child: BottomNavigationBar(
          currentIndex: currentIndex,
          onTap: (i) => _onTap(context, i),
          backgroundColor: const Color(0xFF0D1B2A),
          selectedItemColor: const Color(0xFFD4A84B),
          unselectedItemColor: const Color(0xFF8A9BAD),
          type: BottomNavigationBarType.fixed,
          selectedLabelStyle: TextStyle(
            fontFamily: 'Nunito',
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: TextStyle(
            fontFamily: 'Nunito',
            fontSize: 11,
          ),
          elevation: 0,
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.menu_book_outlined), activeIcon: Icon(Icons.menu_book_rounded), label: 'Lecture'),
            BottomNavigationBarItem(icon: Icon(Icons.local_fire_department_outlined), activeIcon: Icon(Icons.local_fire_department_rounded), label: 'Challenges'),
            BottomNavigationBarItem(icon: Icon(Icons.flag_outlined), activeIcon: Icon(Icons.flag_rounded), label: 'Objectif'),
            BottomNavigationBarItem(icon: Icon(Icons.bar_chart_outlined), activeIcon: Icon(Icons.bar_chart_rounded), label: 'Stats'),
            BottomNavigationBarItem(icon: Icon(Icons.info_outline_rounded), activeIcon: Icon(Icons.info_rounded), label: 'À propos'),
          ],
        ),
      ),
    );
  }
}