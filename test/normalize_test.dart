import 'package:test/test.dart';
import 'package:turkish_search/turkish_search.dart';

void main() {
  group('lowerTurkish', () {
    test('keeps dotted and dotless I apart', () {
      expect(lowerTurkish('IĞDIR İZMİR'), 'ığdır izmir');
    });

    test('lowercases every Turkish capital', () {
      expect(lowerTurkish('ÇĞIİÖŞÜÂÎÛ'), 'çğıiöşüâîû');
    });

    test('composes decomposed Turkish letters', () {
      expect(
        lowerTurkish(
          'C\u0327 g\u0306 o\u0308 s\u0327 U\u0308 a\u0302 I\u0307',
        ),
        'ç ğ ö ş ü â i',
      );
    });

    test('accepts the output of a non-Turkish lowercasing of İ', () {
      expect(lowerTurkish('i\u0307zmir'), 'izmir');
    });

    test('drops invisible format characters', () {
      expect(lowerTurkish('\uFEFFka\u00ADlem\u2060'), 'kalem');
    });

    test('keeps joiners and variation selectors, which shape emoji', () {
      const emoji = '👨\u200D👩 ❤\uFE0F';
      expect(lowerTurkish(emoji), emoji);
      expect(foldTurkish('Şu $emoji'), 'su $emoji');
    });

    test('leaves characters outside the BMP intact', () {
      expect(lowerTurkish('ÇAY 🍵'), 'çay 🍵');
    });

    test('returns an empty string for an empty string', () {
      expect(lowerTurkish(''), '');
    });
  });

  group('foldTurkish', () {
    test('folds Turkish letters, in either case, to ASCII', () {
      expect(foldTurkish('çğıöşü ÇĞİÖŞÜ âîû'), 'cgiosu cgiosu aiu');
    });

    test('leaves other accents alone', () {
      expect(foldTurkish('Café Señor'), 'café señor');
    });

    test('keeps punctuation and spacing', () {
      expect(foldTurkish('  Üç, dört!  '), '  uc, dort!  ');
    });
  });
}
