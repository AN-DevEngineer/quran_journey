import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:url_launcher/url_launcher.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1B2A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A2E42),
        title: Text('À propos',
          style: TextStyle(fontFamily: 'CormorantGaramond',
            fontSize: 22, fontWeight: FontWeight.w700,
            color: const Color(0xFFD4A84B))),
        automaticallyImplyLeading: false,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // Verset d'ouverture
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFF1A2E42),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: const Color(0xFFD4A84B).withValues(alpha: 0.3)),
              ),
              child: Column(children: [
                Text(
                  'وَرَتِّلِ ٱلْقُرْءَانَ تَرْتِيلًا',
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(fontFamily: 'Amiri',
                    fontSize: 24, height: 1.8,
                    color: const Color(0xFFD4A84B)),
                ),
                const SizedBox(height: 10),
                Text(
                  '« Et récite le Coran d\'une récitation posée. »',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Nunito',
                    fontSize: 13, fontStyle: FontStyle.italic,
                    color: const Color(0xFF8A9BAD), height: 1.5),
                ),
                const SizedBox(height: 4),
                Text('Sourate Al-Muzzammil — Verset 4',
                  style: TextStyle(fontFamily: 'Nunito',
                    fontSize: 11, color: const Color(0xFF8A9BAD))),
              ]),
            ),

            const SizedBox(height: 28),

            // Nom + version
            _Section(
              title: 'QuranJourney',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Version 2.0.0',
                    style: TextStyle(fontFamily: 'Nunito',
                      fontSize: 13, color: const Color(0xFF8A9BAD))),
                  const SizedBox(height: 10),
                  Text(
                    'QuranJourney est une application personnelle conçue pour '
                    'motiver et accompagner la lecture du Coran au quotidien. '
                    'Elle a été construite avec une intention simple : rendre la '
                    'progression visible et honnête, en rendant la triche '
                    'difficile grâce à une lecture verset par verset. '
                    'Vous pouvez aussi vous fixer des objectifs de lecture sur '
                    'plusieurs jours : l\'application vous propose chaque jour '
                    'la part à lire.',
                    style: TextStyle(fontFamily: 'Nunito',
                      fontSize: 13, color: const Color(0xFFE8DCC8),
                      height: 1.7),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Fonctionnalites
            _Section(
              title: 'Fonctionnalités',
              child: Column(
                children: [
                  _Feature(icon: Icons.menu_book_rounded,
                    text: 'Lecture verset par verset avec suivi de progression'),
                  _Feature(icon: Icons.grid_view_rounded,
                    text: 'Navigation par Sourate, Juz et Hizb'),
                  _Feature(icon: Icons.bookmark_rounded,
                    text: 'Signet automatique — reprendre là où vous vous êtes arrêté'),
                  _Feature(icon: Icons.flag_rounded,
                    text: 'Objectifs de lecture — choisissez des juz (consécutifs '
                        'ou non) et une durée de 1 à 31 jours'),
                  _Feature(icon: Icons.speed_rounded,
                    text: 'Un extrait chaque jour, calculé pour tenir l\'objectif '
                        'sans jamais couper un verset, avec le suivi du rythme '
                        '(en avance, dans le rythme, en retard)'),
                  _Feature(icon: Icons.local_fire_department_rounded,
                    text: 'Challenges quotidiens calibrés sur votre lecture'),
                  _Feature(icon: Icons.lightbulb_outline_rounded,
                    text: 'Suggestions de sourates selon le moment de la journée '
                        'et de la semaine (Al-Kahf le vendredi, Ya-Sin le matin…)'),
                  _Feature(icon: Icons.wb_sunny_rounded,
                    text: 'Verset du jour sur l\'accueil'),
                  _Feature(icon: Icons.verified_rounded,
                    text: 'Un verset compte une seule fois par jour, quelle que '
                        'soit la façon de le lire (lecture libre, challenge, '
                        'suggestion ou objectif)'),
                  _Feature(icon: Icons.bar_chart_rounded,
                    text: 'Statistiques détaillées et streak journalier'),
                  _Feature(icon: Icons.notifications_rounded,
                    text: 'Rappels de lecture pour garder la constance'),
                  _Feature(icon: Icons.text_fields_rounded,
                    text: 'Taille de police ajustable pour le texte arabe'),
                  _Feature(icon: Icons.auto_awesome_rounded,
                    text: 'Séparateurs Juz/Hizb dans la lecture de sourate'),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Source du Coran
            _Section(
              title: 'Source du texte coranique',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Le texte du Coran utilisé dans cette application provient '
                    'du Tanzil Project (fichier quran-uthmani), transformé en '
                    'format JSON pour l\'intégration dans l\'app.',
                    style: TextStyle(fontFamily: 'Nunito',
                      fontSize: 13, color: const Color(0xFFE8DCC8),
                      height: 1.7),
                  ),
                  const SizedBox(height: 10),
                  RichText(
                    text: TextSpan(
                      style: TextStyle(fontFamily: 'Nunito',
                        fontSize: 13, color: const Color(0xFF8A9BAD)),
                      children: [
                        const TextSpan(text: 'Source officielle : '),
                        TextSpan(
                          text: 'tanzil.net',
                          style: TextStyle(fontFamily: 'Nunito',
                            fontSize: 13,
                            color: const Color(0xFFD4A84B),
                            decoration: TextDecoration.underline,
                            decorationColor: const Color(0xFFD4A84B)),
                          recognizer: TapGestureRecognizer()
                            ..onTap = () => launchUrl(
                              Uri.parse('https://tanzil.net'),
                              mode: LaunchMode.externalApplication),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Conformément aux conditions d\'utilisation du Tanzil Project, '
                    'toute redistribution du texte doit mentionner la source '
                    'et inclure un lien vers tanzil.net pour permettre '
                    'aux utilisateurs de suivre les mises à jour.',
                    style: TextStyle(fontFamily: 'Nunito',
                      fontSize: 12, color: const Color(0xFF8A9BAD),
                      height: 1.6, fontStyle: FontStyle.italic),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Sources des hadiths
            _Section(
              title: 'Sources des hadiths',
              child: Column(
                children: [
                  _Hadith(surah: 'Al-Kahf',
                    text: 'Al-Hakim — authentifié par Al-Albani'),
                  _Hadith(surah: 'Ya-Sin',
                    text: 'Darimi — récitation matinale'),
                  _Hadith(surah: 'Al-Mulk',
                    text: 'Tirmidhi — récitation avant de dormir'),
                  _Hadith(surah: 'As-Sajda',
                    text: 'Ahmad & Tirmidhi — pratique du Prophète ﷺ'),
                  _Hadith(surah: 'Al-Waqi\'a',
                    text: 'Ibn Masoud — récitation chaque nuit'),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Intention
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF1A2E42),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFF3A9E8E).withValues(alpha: 0.3)),
              ),
              child: Column(children: [
                const Icon(Icons.favorite_rounded,
                  color: Color(0xFF3A9E8E), size: 24),
                const SizedBox(height: 12),
                Text(
                  'Cette application a été construite avec une intention sincère : '
                  'faciliter la lecture du Coran et maintenir une constance '
                  'dans cet acte d\'adoration. Qu\'Allah l\'accepte et en '
                  'fasse un bénéfice.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Nunito',
                    fontSize: 13, color: const Color(0xFF8A9BAD),
                    height: 1.7, fontStyle: FontStyle.italic),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Widget child;
  const _Section({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
          style: TextStyle(fontFamily: 'CormorantGaramond',
            fontSize: 20, fontWeight: FontWeight.w700,
            color: const Color(0xFFD4A84B))),
        const SizedBox(height: 4),
        Container(height: 2, width: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFD4A84B).withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(1))),
        const SizedBox(height: 14),
        child,
      ],
    );
  }
}

class _Feature extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Feature({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: const Color(0xFFD4A84B), size: 18),
        const SizedBox(width: 10),
        Expanded(child: Text(text,
          style: TextStyle(fontFamily: 'Nunito',
            fontSize: 13, color: const Color(0xFFE8DCC8), height: 1.5))),
      ]),
    );
  }
}

class _Hadith extends StatelessWidget {
  final String surah;
  final String text;
  const _Hadith({required this.surah, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(0xFFD4A84B).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8)),
          child: Text(surah,
            style: TextStyle(fontFamily: 'Nunito',
              fontSize: 11, fontWeight: FontWeight.w700,
              color: const Color(0xFFD4A84B))),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(text,
          style: TextStyle(fontFamily: 'Nunito',
            fontSize: 12, color: const Color(0xFF8A9BAD), height: 1.5))),
      ]),
    );
  }
}