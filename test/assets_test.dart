import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Garde-fou des ressources : l'app a besoin de ces fichiers pour fonctionner.
// Ce test évite qu'un nettoyage du dossier assets/ ou de pubspec.yaml retire
// par erreur une ressource utilisée. Il est particulièrement utile pour
// surah_order.json : si ce fichier manquait, l'app retomberait silencieusement
// sur l'ordre naturel des sourates pour les challenges, sans aucune erreur.

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<dynamic> loadJson(String path) async =>
      json.decode(await rootBundle.loadString(path));

  test('quran.json : 114 sourates et 6 236 versets numérotés', () async {
    final surahs = await loadJson('assets/data/quran.json') as List;
    expect(surahs.length, 114);

    var verses = 0;
    for (final s in surahs) {
      for (final v in s['verses'] as List) {
        if (v['verse'] > 0) verses++; // le verset 0 est la Basmala
      }
    }
    expect(verses, 6236);
  });

  test('juz_hizb.json : 30 juz et 60 hizb', () async {
    final data = await loadJson('assets/data/juz_hizb.json') as Map;
    expect((data['juz'] as List).length, 30);
    expect((data['hizb'] as List).length, 60);
  });

  test('surah_order.json : les 114 sourates, chacune une seule fois', () async {
    final order = (await loadJson('assets/data/surah_order.json') as List)
        .map((e) => e as int)
        .toList();
    expect(order.length, 114);
    expect(order.toSet(), {for (var n = 1; n <= 114; n++) n});
  });

  test('l\'image de l\'accueil est présente', () async {
    final logo = await rootBundle.load('assets/images/logo_bis.png');
    expect(logo.lengthInBytes, greaterThan(0));
  });
}
