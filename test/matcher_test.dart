import 'package:test/test.dart';
import 'package:turkish_search/turkish_search.dart';

void main() {
  final matcher = TurkishMatcher();
  final exactOnly = TurkishMatcher(
    options: const TurkishMatchOptions.exact(),
  );
  final noFolding = TurkishMatcher(
    options: const TurkishMatchOptions(foldDiacritics: false),
  );

  TurkishMatchKind? kind(String query, String text) =>
      matcher.match(query, text)?.kind;

  group('queries without Turkish letters', () {
    test('match text written with them', () {
      expect(kind('cilek', 'Çilek'), TurkishMatchKind.exact);
      expect(kind('izmir', 'İzmir'), TurkishMatchKind.exact);
      expect(kind('findik', 'Fındık'), TurkishMatchKind.exact);
      expect(kind('gozluk', 'Gözlük'), TurkishMatchKind.exact);
    });

    test('report that folding was needed', () {
      expect(matcher.match('cilek', 'Çilek')!.usedFolding, isTrue);
      expect(matcher.match('çilek', 'Çilek')!.usedFolding, isFalse);
      // Case alone is not folding.
      expect(matcher.match('İZMİR', 'izmir')!.usedFolding, isFalse);
    });
  });

  group('casing', () {
    test('matches capital queries', () {
      expect(matcher.matches('ÇİLEK', 'çilek'), isTrue);
      expect(matcher.matches('IŞIK', 'Işık'), isTrue);
    });

    test('forgives a dotless capital I while folding', () {
      expect(matcher.matches('IZMIR', 'İzmir'), isTrue);
    });

    test('keeps İ and I apart when folding is off', () {
      expect(noFolding.matches('izmir', 'İzmir'), isTrue);
      expect(noFolding.matches('IZMIR', 'İzmir'), isFalse);
      expect(noFolding.matches('ışık', 'IŞIK'), isTrue);
      expect(noFolding.matches('isik', 'IŞIK'), isFalse);
      expect(noFolding.matches('cilek', 'Çilek'), isFalse);
    });
  });

  group('empty input', () {
    test('a query without words matches nothing', () {
      expect(matcher.match('', 'Kalem'), isNull);
      expect(matcher.match('   \t\n', 'Kalem'), isNull);
      expect(matcher.match('?!.,', 'Kalem?!'), isNull);
      expect(matcher.match('🍓', 'Çilek 🍓'), isNull);
    });

    test('an empty text matches nothing', () {
      expect(matcher.match('kalem', ''), isNull);
    });
  });

  group('word boundaries', () {
    test('punctuation and line breaks separate words', () {
      expect(exactOnly.matches('peynir', 'süt,peynir;yoğurt'), isTrue);
      expect(exactOnly.matches('yogurt', 'süt\nyoğurt.'), isTrue);
    });

    test('a hyphenated query needs both parts', () {
      expect(matcher.matches('e-posta', 'E-posta adresi'), isTrue);
      expect(matcher.matches('e-posta', 'Posta kutusu'), isFalse);
    });

    test('numbers are words', () {
      expect(exactOnly.matches('500', 'Defter 500 sayfa'), isTrue);
      expect(exactOnly.matches('50', 'Defter 500 sayfa'), isFalse);
    });
  });

  group('multiple words', () {
    test('every query word has to match', () {
      expect(matcher.matches('mavi kalem', 'Mavi tükenmez kalem'), isTrue);
      expect(matcher.matches('kırmızı kalem', 'Mavi kalem'), isFalse);
    });

    test('order does not matter but is recorded', () {
      expect(matcher.match('mavi kalem', 'Mavi kalem')!.isPhrase, isTrue);
      expect(matcher.match('kalem mavi', 'Mavi kalem')!.isPhrase, isFalse);
    });

    test('the weakest word decides the kind', () {
      expect(kind('mavi kale', 'Mavi kalemlik'), TurkishMatchKind.prefix);
    });
  });

  group('exact-only options', () {
    test('bal does not match balık', () {
      expect(exactOnly.matches('bal', 'Balık'), isFalse);
      expect(exactOnly.matches('bal', 'Süzme bal'), isTrue);
    });

    test('suffixed forms do not match', () {
      expect(exactOnly.matches('simit', 'Simidi'), isFalse);
      expect(exactOnly.matches('izmir', "İzmir'de"), isFalse);
    });

    test('folding can still be turned off', () {
      final strict = TurkishMatcher(
        options: const TurkishMatchOptions.exact(foldDiacritics: false),
      );
      expect(strict.matches('su', 'Şu'), isFalse);
      expect(exactOnly.matches('su', 'Şu'), isTrue);
    });
  });

  group('prefixes', () {
    test('default options match a beginning as a prefix', () {
      expect(kind('bal', 'Balık'), TurkishMatchKind.prefix);
      expect(kind('çil', 'Çilek'), TurkishMatchKind.prefix);
    });

    test('short query words are protected', () {
      expect(matcher.matches('ba', 'Balık'), isFalse);
    });

    test('the minimum length is configurable', () {
      final eager = TurkishMatcher(
        options: const TurkishMatchOptions(minPrefixLength: 1),
      );
      expect(eager.matches('b', 'Balık'), isTrue);
    });

    test('can be switched off', () {
      final noPrefix = TurkishMatcher(
        options: const TurkishMatchOptions(matchPrefixes: false),
      );
      expect(noPrefix.matches('çil', 'Çilek'), isFalse);
      expect(noPrefix.matches('simit', 'Simidi'), isTrue);
    });

    test('never match the middle or the end of a word', () {
      expect(matcher.matches('ilek', 'Çilek'), isFalse);
    });
  });

  group('apostrophes', () {
    test('the part before one matches as a stem', () {
      expect(kind('izmir', "İzmir'de"), TurkishMatchKind.suffix);
      expect(kind('izmir', 'İzmir’den sonra'), TurkishMatchKind.suffix);
    });

    test('the whole word matches with or without it', () {
      expect(kind('izmirde', "İzmir'de"), TurkishMatchKind.exact);
      expect(kind("izmir'de", "İzmir'de"), TurkishMatchKind.exact);
    });

    test('a query with one finds the bare stem', () {
      expect(kind("izmir'de", 'İzmir'), TurkishMatchKind.suffix);
    });

    test('the part after one is not a word of its own', () {
      expect(matcher.matches('de', "İzmir'de"), isFalse);
      expect(matcher.matches('brien', "O'Brien"), isFalse);
      expect(matcher.matches('obrien', "O'Brien"), isTrue);
    });

    test('a quoting apostrophe is not part of the word', () {
      expect(exactOnly.matches('kalem', "'Kalem' dedi"), isTrue);
    });
  });
}
