import 'dart:math';

import 'package:test/test.dart';
import 'package:turkish_search/turkish_search.dart';

void main() {
  final matcher = TurkishMatcher();

  List<String> highlighted(String query, String text, [TurkishMatcher? using]) {
    final match = (using ?? matcher).match(query, text);
    return [
      for (final range in match!.ranges) text.substring(range.start, range.end),
    ];
  }

  test('offsets refer to the original text', () {
    final match = matcher.match('izmir', 'Güzel İZMİR')!;
    expect(match.ranges, [(start: 6, end: 11)]);
    expect(highlighted('cilek', 'Taze Çilek'), ['Çilek']);
  });

  test('a prefix highlights only what was typed', () {
    expect(highlighted('çil', 'Çilek'), ['Çil']);
  });

  test('a suffix match highlights the whole word', () {
    expect(highlighted('simit', 'Taze simidi'), ['simidi']);
    expect(highlighted('simidi', 'Taze Simit'), ['Simit']);
  });

  test('an apostrophe stem highlights up to the apostrophe', () {
    expect(highlighted('izmir', "İzmir'de"), ['İzmir']);
    expect(highlighted('izmirde', "İzmir'de"), ["İzmir'de"]);
  });

  test('several words give sorted, separate ranges', () {
    expect(highlighted('kalem mavi', 'Mavi uçlu kalem'), ['Mavi', 'kalem']);
  });

  test('words matching the same place are merged', () {
    expect(highlighted('kal kalem', 'Kalem'), ['Kalem']);
  });

  test('decomposed letters stay whole', () {
    const text = 'C\u0327ilek rec\u0327eli';
    expect(highlighted('çilek', text), ['C\u0327ilek']);
    expect(highlighted('reçeli', text), ['rec\u0327eli']);
    final eager = TurkishMatcher(
      options: const TurkishMatchOptions(minPrefixLength: 1),
    );
    expect(highlighted('c', text, eager), ['C\u0327']);
  });

  test('a range never ends before a combining mark', () {
    // x + combining acute has no precomposed Turkish form.
    expect(highlighted('max', 'Maxx\u0301'), ['Max']);
    expect(highlighted('max', 'Max\u0301im'), ['Max\u0301']);
  });

  test('combining marks outside the BMP stay with their letter', () {
    expect(highlighted('max', 'Max\u{1D167}im'), ['Max\u{1D167}']);
  });

  test('search ignores joiners and variation selectors', () {
    expect(highlighted('kalem', 'ka\u200Dlem'), ['ka\u200Dlem']);
    expect(highlighted('kalem', 'kalem\uFE0F seti'), ['kalem']);
  });

  test('offsets are UTF-16 code units, after emoji too', () {
    final match = matcher.match('çay', '🍵🍵 Çay')!;
    expect(match.ranges, [(start: 5, end: 8)]);
  });

  test('characters outside the BMP are not split', () {
    expect(highlighted('𝒜bc', 'x 𝒜bcd'), ['𝒜bc']);
  });

  test('a soft hyphen inside a word is covered by the range', () {
    expect(highlighted('kalem', 'Ka\u00ADlem'), ['Ka\u00ADlem']);
  });

  test('random input gives valid ranges and never throws', () {
    const alphabet = [
      'a', 'ç', 'İ', 'I', 'ı', 'k', 'g', ' ', ' ', "'", '-', '.', //
      '\u0327', '\u0307', '\u0301', '\u00AD', '🍓', '𝒜', '1',
    ];
    final random = Random(7);
    String sample(int length) => [
          for (var i = 0; i < length; i++)
            alphabet[random.nextInt(alphabet.length)],
        ].join();

    final eager = TurkishMatcher(
      options: const TurkishMatchOptions(
        minPrefixLength: 1,
        minStemLength: 1,
        minSofteningStemLength: 2,
      ),
    );
    var matched = 0;
    for (var run = 0; run < 3000; run++) {
      final text = sample(random.nextInt(20));
      // Half of the queries are cut from the text so that many of them match.
      var query = sample(1 + random.nextInt(4));
      if (run.isEven && text.isNotEmpty) {
        final start = random.nextInt(text.length);
        query = text.substring(
            start, start + random.nextInt(4).clamp(0, text.length - start));
      }
      final match = eager.match(query, text);
      if (match == null) continue;
      matched++;
      var previousEnd = -1;
      for (final range in match.ranges) {
        final context = '"$query" in "$text"';
        expect(range.start, greaterThan(previousEnd), reason: context);
        expect(range.end, greaterThan(range.start), reason: context);
        expect(range.end, lessThanOrEqualTo(text.length), reason: context);
        for (final edge in [range.start, range.end]) {
          if (edge < text.length) {
            final unit = text.codeUnitAt(edge);
            expect(unit >= 0xDC00 && unit <= 0xDFFF, isFalse, reason: context);
          }
        }
        previousEnd = range.end;
      }
    }
    expect(matched, greaterThan(100), reason: 'the input must produce matches');
  });
}
