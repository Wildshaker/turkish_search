import 'package:test/test.dart';
import 'package:turkish_search/turkish_search.dart';

class Product {
  const Product(this.name, [this.tags = const []]);

  final String name;
  final List<String> tags;
}

TurkishIndex<String> indexOf(List<String> items, {TurkishMatcher? matcher}) =>
    TurkishIndex(items, text: (s) => s, matcher: matcher);

List<String> search(TurkishIndex<String> index, String query) =>
    [for (final hit in index.search(query)) hit.item];

void main() {
  group('generic collections', () {
    const products = [
      Product('Mavi Kalem', ['kırtasiye']),
      Product('Çay Bardağı', ['mutfak', 'cam']),
    ];
    final index = TurkishIndex(
      products,
      text: (p) => p.name,
      keywords: (p) => p.tags,
    );

    test('hits carry the original object and its text', () {
      final hit = index.search('cay').single;
      expect(hit.item, same(products[1]));
      expect(hit.text, 'Çay Bardağı');
    });

    test('keywords can satisfy query words', () {
      final hit = index.search('mutfak bardak').single;
      expect(hit.match.usedKeywords, isTrue);
      expect(hit.match.ranges, [(start: 4, end: 11)]);
    });

    test('a keyword-only hit has nothing to highlight', () {
      expect(index.search('kirtasiye').single.match.ranges, isEmpty);
    });

    test('the collection is copied when the index is built', () {
      final source = ['Kalem'];
      final snapshot = indexOf(source);
      source.add('Kalemlik');
      expect(snapshot.length, 1);
      expect(search(snapshot, 'kalem'), ['Kalem']);
    });

    test('an empty collection gives no hits', () {
      expect(indexOf([]).search('kalem'), isEmpty);
    });
  });

  group('ranking', () {
    test('exact, then suffix, then prefix', () {
      final index = indexOf(['Kalemlik', 'Kalemler', 'Kalem']);
      expect(search(index, 'kalem'), ['Kalem', 'Kalemler', 'Kalemlik']);
    });

    test('a spelling match beats a folded one', () {
      expect(search(indexOf(['Su', 'Şu']), 'şu'), ['Şu', 'Su']);
      expect(search(indexOf(['Şu', 'Su']), 'su'), ['Su', 'Şu']);
    });

    test('the primary text beats keywords', () {
      final index = TurkishIndex(
        const [
          Product('Termos', ['çay']),
          Product('Bitki çayı'),
        ],
        text: (p) => p.name,
        keywords: (p) => p.tags,
      );
      // "çay" is exact in a keyword and only a suffix form in the name.
      expect(
        [for (final hit in index.search('çay')) hit.item.name],
        ['Termos', 'Bitki çayı'],
      );
      expect(
        [for (final hit in index.search('termos')) hit.item.name],
        ['Termos'],
      );
    });

    test('a phrase beats scattered words', () {
      final index = indexOf(['Kalem ve mavi silgi', 'Uzun mavi kalem']);
      expect(search(index, 'mavi kalem').first, 'Uzun mavi kalem');
    });

    test('an earlier word beats a later one', () {
      final index = indexOf(['Yeşil çay', 'Çay makinesi']);
      expect(search(index, 'çay'), ['Çay makinesi', 'Yeşil çay']);
    });

    test('fewer unrelated words rank higher', () {
      final index = indexOf(['Defter kalın kapaklı', 'Defter seti']);
      expect(search(index, 'defter').first, 'Defter seti');
    });

    test('equal relevance keeps the original order', () {
      final names = [for (var i = 0; i < 40; i++) 'Kalem $i'];
      expect(search(indexOf(names), 'kalem'), names);
    });

    test('repeated searches return the same order', () {
      final index = indexOf(['Kalemlik', 'Mavi kalem', 'Kalem', 'Kalemler']);
      final first = search(index, 'kalem');
      search(index, 'mavi');
      for (var i = 0; i < 3; i++) {
        expect(search(index, 'kalem'), first);
      }
    });
  });

  group('repeated query words', () {
    test('may share one text word', () {
      final match = TurkishMatcher().match('kalem kalem', 'Kalem')!;
      expect(match.ranges, [(start: 0, end: 5)]);
      expect(match.isPhrase, isFalse);
    });

    test('use different text words when there are several', () {
      final match = TurkishMatcher().match('çok çok', 'Çok çok')!;
      expect(match.isPhrase, isTrue);
      expect(match.unmatchedWordCount, 0);
    });

    test('do so inside a multi-word alias key too', () {
      final matcher = TurkishMatcher(
        aliases: {
          'çok çok': ['pek'],
        },
      );
      final match = matcher.match('çok çok', 'Çok çok')!;
      expect(match.isPhrase, isTrue);
      expect(match.unmatchedWordCount, 0);
    });
  });

  group('limits and empty queries', () {
    final index = indexOf(['Kalem', 'Kalemler', 'Kalemlik']);

    test('limit keeps the best results', () {
      expect(
        [for (final hit in index.search('kalem', limit: 2)) hit.item],
        ['Kalem', 'Kalemler'],
      );
      expect(index.search('kalem', limit: 10), hasLength(3));
      expect(index.search('kalem', limit: 0), isEmpty);
    });

    test('a negative limit is an error', () {
      expect(() => index.search('kalem', limit: -1), throwsRangeError);
    });

    test('a query without words returns nothing', () {
      expect(index.search(''), isEmpty);
      expect(index.search('  ...  '), isEmpty);
    });
  });

  group('aliases', () {
    final matcher = TurkishMatcher(
      aliases: {
        'tv': ['televizyon'],
        'cep tel': ['akıllı telefon'],
        'pc': ['bilgisayar', 'dizüstü'],
      },
    );
    final index = indexOf(
      ['Televizyon sehpası', 'Akıllı telefon kılıfı', 'Dizüstü çantası'],
      matcher: matcher,
    );

    test('an alias finds the replacement word', () {
      final hit = index.search('tv').single;
      expect(hit.item, 'Televizyon sehpası');
      expect(hit.match.usedAlias, isTrue);
    });

    test('keys and values may have several words', () {
      expect(search(index, 'cep tel kilif'), ['Akıllı telefon kılıfı']);
    });

    test('any of the values is enough', () {
      expect(search(index, 'pc'), ['Dizüstü çantası']);
    });

    test('aliases work in one direction', () {
      expect(matcher.matches('televizyon', 'TV ünitesi'), isFalse);
    });

    test('the typed word is preferred when it matches as well', () {
      final match = matcher.match('tv', 'TV (televizyon)')!;
      expect(match.usedAlias, isFalse);
      expect(match.ranges, [(start: 0, end: 2)]);
    });

    test('keys only match whole words', () {
      expect(matcher.matches('tvci', 'Televizyon'), isFalse);
    });

    test('a key or value without a word is rejected', () {
      expect(
        () => TurkishMatcher(aliases: {
          '--': ['x']
        }),
        throwsArgumentError,
      );
      expect(
        () => TurkishMatcher(aliases: {
          'x': ['  ']
        }),
        throwsArgumentError,
      );
    });
  });
}
