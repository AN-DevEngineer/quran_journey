import 'package:material_ui/material_ui.dart';
import 'package:quran_journey/utils/suggestion_service.dart';

class SuggestionCard extends StatelessWidget {
  final SurahSuggestion suggestion;
  final bool isRead;
  final VoidCallback onRead;

  const SuggestionCard({
    super.key,
    required this.suggestion,
    required this.isRead,
    required this.onRead,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16), // réduit de 20 à 16
      decoration: BoxDecoration(
        color: isRead
            ? const Color(0xFF2D7D6F).withValues(alpha: 0.12)
            : const Color(0xFF1A2E42),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isRead
              ? const Color(0xFF3A9E8E).withValues(alpha: 0.45)
              : const Color(0xFFD4A84B).withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min, // important
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // En-tête
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isRead
                      ? const Color(0xFF3A9E8E).withValues(alpha: 0.15)
                      : const Color(0xFFD4A84B).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isRead
                        ? const Color(0xFF3A9E8E).withValues(alpha: 0.4)
                        : const Color(0xFFD4A84B).withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isRead
                          ? Icons.check_circle_rounded
                          : Icons.menu_book_rounded,
                      size: 13,
                      color: isRead
                          ? const Color(0xFF3A9E8E)
                          : const Color(0xFFD4A84B),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isRead ? 'Lue aujourd\'hui' : suggestion.moment,
                      style: TextStyle(fontFamily: 'Nunito',
                        fontSize: 11, fontWeight: FontWeight.w700,
                        color: isRead
                            ? const Color(0xFF3A9E8E)
                            : const Color(0xFFD4A84B),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 10), // réduit de 14 à 10

          // Nom arabe + latin
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(suggestion.surahName,
                      style: TextStyle(fontFamily: 'CormorantGaramond',
                        fontSize: 22, fontWeight: FontWeight.w700,
                        color: isRead
                            ? const Color(0xFF3A9E8E)
                            : const Color(0xFFD4A84B),
                      ),
                    ),
                    Text('Sourate ${suggestion.surahNumber}',
                      style: TextStyle(fontFamily: 'Nunito',
                        fontSize: 12, color: const Color(0xFF8A9BAD),
                      ),
                    ),
                  ],
                ),
              ),
              Text(suggestion.surahArabic,
                style: TextStyle(fontFamily: 'Amiri',
                  fontSize: 26, color: isRead
                      ? const Color(0xFF3A9E8E).withValues(alpha: 0.7)
                      : const Color(0xFFD4A84B).withValues(alpha: 0.8),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10), // réduit de 14 à 10
          Divider(color: const Color(0xFF243D56), height: 1),
          const SizedBox(height: 8), // réduit de 12 à 8

          // Hadith
          Text(suggestion.hadith,
            style: TextStyle(fontFamily: 'Nunito',
              fontSize: 12, color: const Color(0xFFE8DCC8),
              height: 1.6, fontStyle: FontStyle.italic,
            ),
          ),
          const SizedBox(height: 2), // réduit de 4 à 2
          Text('— ${suggestion.source}',
            style: TextStyle(fontFamily: 'Nunito',
              fontSize: 11, color: const Color(0xFF8A9BAD),
            ),
          ),

          const SizedBox(height: 12), // réduit de 16 à 12

          // Bouton
          if (!isRead)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onRead,
                icon: const Icon(Icons.menu_book_rounded, size: 16),
                label: Text('Lire ${suggestion.surahName}',
                  style: TextStyle(fontFamily: 'Nunito',
                    fontSize: 14, fontWeight: FontWeight.w700,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD4A84B),
                  foregroundColor: const Color(0xFF0D1B2A),
                  padding: const EdgeInsets.symmetric(vertical: 10), // réduit de 12 à 10
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
              ),
            )
          else
            Row(
              children: [
                const Icon(Icons.auto_awesome_rounded,
                  color: Color(0xFF3A9E8E), size: 16),
                const SizedBox(width: 6),
                Text('MashAllah, sourate lue aujourd\'hui !',
                  style: TextStyle(fontFamily: 'Nunito',
                    fontSize: 12, fontWeight: FontWeight.w600,
                    color: const Color(0xFF3A9E8E),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}