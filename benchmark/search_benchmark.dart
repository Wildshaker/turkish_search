/// Measures index building and searching on synthetic product-like names.
///
/// Run with `dart run benchmark/search_benchmark.dart`, or compile first with
/// `dart compile exe` to measure ahead-of-time compiled code. The data is
/// generated from a fixed seed, so every run searches the same collection.
library;

import 'dart:io';
import 'dart:math';

import 'package:turkish_search/turkish_search.dart';

const _adjectives = [
  'Kırmızı', 'Mavi', 'Yeşil', 'Küçük', 'Büyük', 'Taze', 'Ahşap', 'Cam', //
  'Çelik', 'Pamuklu', 'Katlanır', 'Şık', 'Hafif', 'Işıklı', 'Sessiz',
];
const _nouns = [
  'kalem', 'defter', 'bardak', 'sandalye', 'gözlük', 'simit', 'çilek', //
  'fındık', 'kitaplık', 'şemsiye', 'çanta', 'lamba', 'yastık', 'tabak',
];
const _tails = [
  'seti', 'kutusu', 'askısı', 'kılıfı', 'standı', 'paketi', 'örtüsü', //
];

const _queries = [
  'kalem',
  'cilek',
  'gozlugu',
  'kirmizi defter',
  'kit',
  'lambalar',
  'bulunmayan',
];

List<String> _names(int count) {
  final random = Random(42);
  String pick(List<String> list) => list[random.nextInt(list.length)];
  return [
    for (var i = 0; i < count; i++)
      '${pick(_adjectives)} ${pick(_nouns)} ${pick(_tails)} ${i % 100}',
  ];
}

double _median(List<int> microseconds) {
  microseconds.sort();
  return microseconds[microseconds.length ~/ 2] / 1000;
}

void main() {
  print('Dart ${Platform.version}');
  print('${Platform.operatingSystemVersion}, '
      '${Platform.numberOfProcessors} logical processors');

  for (final size in [100, 1000, 10000]) {
    final names = _names(size);
    TurkishIndex<String> build() => TurkishIndex(names, text: (name) => name);

    for (var i = 0; i < 5; i++) {
      build();
    }
    final buildTimes = <int>[];
    late TurkishIndex<String> index;
    for (var i = 0; i < 21; i++) {
      final watch = Stopwatch()..start();
      index = build();
      buildTimes.add(watch.elapsedMicroseconds);
    }

    print('\n$size items: build ${_median(buildTimes).toStringAsFixed(2)} ms');
    for (final query in _queries) {
      for (var i = 0; i < 20; i++) {
        index.search(query, limit: 20);
      }
      final times = <int>[];
      var hits = 0;
      for (var i = 0; i < 101; i++) {
        final watch = Stopwatch()..start();
        final result = index.search(query, limit: 20);
        times.add(watch.elapsedMicroseconds);
        hits = result.length;
      }
      print('  search "$query": ${_median(times).toStringAsFixed(3)} ms '
          '($hits returned)');
    }
  }
}
