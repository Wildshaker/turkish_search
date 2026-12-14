import 'package:test/test.dart';
import 'package:turkish_search/turkish_search.dart';

void main() {
  // Prefixes are off so that only the suffix rules can produce a match.
  final matcher = TurkishMatcher(
    options: const TurkishMatchOptions(matchPrefixes: false),
  );

  void matchesAll(Map<String, String> pairs) {
    pairs.forEach((query, text) {
      expect(
        matcher.match(query, text)?.kind,
        TurkishMatchKind.suffix,
        reason: '$query -> $text',
      );
    });
  }

  void matchesNone(Map<String, String> pairs) {
    pairs.forEach((query, text) {
      expect(matcher.match(query, text), isNull, reason: '$query -> $text');
    });
  }

  group('softening', () {
    test('finds a softened stem in the text', () {
      matchesAll({
        'simit': 'Simidi',
        'kitap': 'Kitabı',
        'ağaç': 'Ağacı',
        'gözlük': 'Gözlüğü',
        'renk': 'Rengi',
      });
    });

    test('accepts a softened form in the query', () {
      matchesAll({'simidi': 'Simit', 'kitabı': 'Kitap', 'rengi': 'Renk'});
    });

    test('requires a vowel after the softened consonant', () {
      matchesNone({'kitap': 'Kitablar', 'simit': 'Simidde'});
    });

    test('leaves short stems alone', () {
      matchesNone({'top': 'Tobu'});
      final noFolding = TurkishMatcher(
        options: const TurkishMatchOptions(foldDiacritics: false),
      );
      expect(noFolding.matches('saç', 'Sacı'), isFalse);
    });

    test('can be switched off', () {
      final hard = TurkishMatcher(
        options: const TurkishMatchOptions(
          matchPrefixes: false,
          softening: false,
        ),
      );
      expect(hard.matches('simit', 'Simidi'), isFalse);
      expect(hard.matches('simit', 'Simitler'), isTrue);
    });
  });

  group('noun suffixes', () {
    test('plural and possessive', () {
      matchesAll({
        'kalem': 'Kalemler',
        'kalemim': 'Kalem',
        'masa': 'Masam',
        'araba': 'Arabası',
        'defter': 'Defterleri',
      });
    });

    test('cases, with buffer consonants and d/t', () {
      matchesAll({
        'kapı': 'Kapıya',
        'defter': 'Defterle',
        'bahçe': 'Bahçede',
        'çarşaf': 'Çarşaftan',
        'masa': 'Masanın',
      });
    });

    test('chains, with a pronominal n after the third person', () {
      matchesAll({
        'bahçe': 'Bahçelerimizden',
        'okul': 'Okulunda',
        'araba': 'Arabasının',
        'kitap': 'Kitaplarımızdan',
      });
    });

    test('rejects forms that break vowel harmony', () {
      matchesNone({'bal': 'Balina', 'kitap': 'Kitape', 'gözlük': 'Gözlüğı'});
    });

    test('rejects the wrong d/t or a missing buffer', () {
      matchesNone(
          {'çarşaf': 'Çarşafdan', 'bahçe': 'Bahçeye1', 'masa': 'Masaa'});
    });

    test('does not strip what is not an inflection', () {
      matchesNone({'bal': 'Balık', 'tuz': 'Tuzlu', 'göz': 'Gözlük'});
    });

    test('needs a vowel in the stem', () {
      matchesNone({'tvr': 'Tvrler'});
    });
  });

  group('short stems', () {
    test('take no suffixes by default', () {
      matchesNone({'ev': 'Evde', 'at': 'Adı'});
    });

    test('can be allowed', () {
      final shortStems = TurkishMatcher(
        options: const TurkishMatchOptions(minStemLength: 2),
      );
      expect(shortStems.matches('ev', 'Evde'), isTrue);
    });
  });

  group('queries typed without Turkish letters', () {
    test('may carry suffixes', () {
      matchesAll({'gozlugu': 'Gözlük', 'findigi': 'Fındık', 'agac': 'Ağacı'});
    });

    test('are forgiven only if the query word has no Turkish letter', () {
      matchesNone({'fındiği': 'Fındık'});
    });

    test('are not forgiven when folding is off', () {
      final noFolding = TurkishMatcher(
        options: const TurkishMatchOptions(foldDiacritics: false),
      );
      expect(noFolding.matches('gozlugu', 'Gözlük'), isFalse);
    });
  });

  group('lenient suffix vowels', () {
    test('count as folding', () {
      expect(matcher.match('arabasi', 'Araba')!.usedFolding, isTrue);
      expect(matcher.match('balina', 'Bal')!.usedFolding, isTrue);
      expect(matcher.match('kalemi', 'Kalem')!.usedFolding, isFalse);
      expect(matcher.match('arabası', 'Araba')!.usedFolding, isFalse);
    });

    test('rank below a correctly spelled inflection', () {
      final index = TurkishIndex(
        ['Bal', 'Balinalar', 'Balina'],
        text: (s) => s,
      );
      expect(
        [for (final hit in index.search('balina')) hit.item],
        ['Balina', 'Balinalar', 'Bal'],
      );
    });
  });

  group('apostrophes', () {
    test('a stem may not reach past one', () {
      matchesNone({'alin': "Ali'nin"});
      expect(
        TurkishMatcher().match('alin', "Ali'nin")!.kind,
        TurkishMatchKind.prefix,
      );
    });

    test('one after a single letter does not limit the stem', () {
      matchesAll({'obrien': "O'Brien'in"});
    });
  });

  group('documented limitations', () {
    test('vowel dropping, doubling and irregular stems are not handled', () {
      matchesNone({'burun': 'Burnu', 'hak': 'Hakkı', 'saat': 'Saati'});
    });

    test('verb forms are not handled', () {
      matchesNone({'gel': 'Geliyor'});
    });

    test('a different word that looks inflected still matches', () {
      // "kara" (land, black) is also "kar" (snow) with a dative ending.
      matchesAll({'kar': 'Kara'});
      // Typed without Turkish letters, "balina" can read as "balına".
      matchesAll({'balina': 'Bal'});
      // Folded, "saç" (hair) is "sac" (sheet metal).
      matchesAll({'saç': 'Sacı'});
      // "cami" (mosque) reads as "camı", the glass.
      matchesAll({'cami': 'Cam'});
    });

    test('text typed without Turkish letters is read strictly', () {
      // Should be "Kitabı" and "Arabası".
      matchesNone({'kitap': 'Kitabi', 'araba': 'Arabasi'});
    });
  });
}
