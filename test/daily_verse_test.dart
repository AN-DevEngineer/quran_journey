import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_journey/models/surah.dart';
import 'package:quran_journey/providers/daily_verse_provider.dart';
import 'package:quran_journey/providers/quran_provider.dart';

/// Remplace le chargement du Coran (assets + base de données) par des
/// sourates fournies par le test.
class _FakeQuran extends QuranNotifier {
  final List<Surah> data;
  _FakeQuran(this.data);

  @override
  Future<List<Surah>> build() async => data;
}

Surah _surah(int number, int verses) => Surah.fromJson({
      'surah': number,
      'name': 'S$number',
      'verses': [
        for (var v = 1; v <= verses; v++)
          {'verse': v, 'text': 'texte $number:$v', 'total_chars': 10},
      ],
    }, {});

Future<ProviderContainer> _container(List<Surah> data) async {
  final container = ProviderContainer(
    overrides: [quranProvider.overrideWith(() => _FakeQuran(data))],
  );
  addTearDown(container.dispose);
  await container.read(quranProvider.future);
  return container;
}

void main() {
  test('aucun verset du jour tant que le Coran est vide', () async {
    final container = await _container([]);
    expect(container.read(dailyVerseProvider), isNull);
  });

  test('le verset du jour appartient bien aux données chargées', () async {
    final data = [_surah(1, 7), _surah(2, 286), _surah(3, 200)];
    final container = await _container(data);

    final result = container.read(dailyVerseProvider);
    expect(result, isNotNull);
    expect(data, contains(result!.surah));
    expect(result.surah.verses, contains(result.verse));
  });

  test('le verset du jour est le même pour une même date', () async {
    final data = [_surah(1, 7), _surah(2, 286), _surah(3, 200)];
    final a = (await _container(data)).read(dailyVerseProvider)!;
    final b = (await _container(data)).read(dailyVerseProvider)!;

    expect(a.surah.surah, b.surah.surah);
    expect(a.verse.verse, b.verse.verse);
  });
}
