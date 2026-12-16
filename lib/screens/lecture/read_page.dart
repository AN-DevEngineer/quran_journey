import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_journey/screens/lecture/surah_list_page.dart';
import 'package:quran_journey/screens/lecture/juz_list_page.dart';
import 'package:quran_journey/screens/lecture/hizb_list_page.dart';

class ReadPage extends ConsumerStatefulWidget {
  const ReadPage({super.key});

  @override
  ConsumerState<ReadPage> createState() => _ReadPageState();
}

class _ReadPageState extends ConsumerState<ReadPage> {
  int _selectedIndex = 0;

  static const _tabs = [
    (label: 'Sourates', icon: Icons.list_alt_rounded),
    (label: 'Juz',      icon: Icons.grid_view_rounded),
    (label: 'Hizb',     icon: Icons.apps_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1B2A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A2E42),
        title: Text('Lecture',
          style: TextStyle(fontFamily: 'CormorantGaramond',
            fontSize: 22, fontWeight: FontWeight.w700,
            color: const Color(0xFFD4A84B))),
        iconTheme: const IconThemeData(color: Color(0xFFD4A84B)),
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFF0D1B2A),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: List.generate(_tabs.length, (i) {
                final isSelected = _selectedIndex == i;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedIndex = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFFD4A84B)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(_tabs[i].icon, size: 16,
                            color: isSelected
                                ? const Color(0xFF0D1B2A)
                                : const Color(0xFF8A9BAD)),
                          const SizedBox(width: 6),
                          Text(_tabs[i].label,
                            style: TextStyle(fontFamily: 'Nunito',
                              fontSize: 13,
                              fontWeight: isSelected
                                  ? FontWeight.w700 : FontWeight.w500,
                              color: isSelected
                                  ? const Color(0xFF0D1B2A)
                                  : const Color(0xFF8A9BAD))),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: const [
          SurahListPage(),
          JuzListPage(),
          HizbListPage(),
        ],
      ),
    );
  }
}
