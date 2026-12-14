/// A deliberately small grammar of Turkish noun inflection.
///
/// Order: stem + plural + possessive + case. Vowel harmony, buffer consonants
/// and `d/t` assimilation are checked. Verb inflection, derivational suffixes
/// and irregular stems are out of scope.
library;

import 'normalize.dart';

const _backVowels = 'aıouâû';
const _frontVowels = 'eiöüî';
const _voiceless = 'pçtkfhsş';

/// Longest chain the grammar can produce (`larımızdan`, `lerinizden`).
const _maxChainLength = 10;

/// Whether [unit] is a lowercase Turkish vowel.
bool isVowel(int unit) {
  final char = String.fromCharCode(unit);
  return _backVowels.contains(char) || _frontVowels.contains(char);
}

/// Whether [rest] is a valid suffix chain after [stem].
///
/// Both are Turkish lowercase. [stem] must be spelled as in the searched text,
/// because it decides vowel harmony. With [lenient], [rest] may be typed
/// without Turkish letters (`i` for `ı`, `u` for `ü`).
bool isSuffixChain(String rest, String stem, {required bool lenient}) {
  if (rest.isEmpty || rest.length > _maxChainLength) return false;

  String? vowel;
  for (var i = stem.length - 1; i >= 0; i--) {
    if (isVowel(stem.codeUnitAt(i))) {
      vowel = stem[i];
      break;
    }
  }
  // Without a vowel (abbreviations, numbers) harmony cannot be checked.
  if (vowel == null) return false;

  final chain = _Chain(rest, lenient);
  return chain
      .matches((position: 0, last: stem[stem.length - 1], vowel: vowel));
}

typedef _Cursor = ({int position, String last, String vowel});

class _Chain {
  _Chain(this.rest, this.lenient);

  final String rest;
  final bool lenient;

  bool _done(_Cursor cursor) => cursor.position == rest.length;

  /// Plural (optional), then possessive (optional), then case (optional).
  bool matches(_Cursor start) {
    if (_possessive(start)) return true;
    final plural = _apply(start, 'lAr');
    return plural != null && (_done(plural) || _possessive(plural));
  }

  bool _possessive(_Cursor cursor) {
    if (_case(cursor, thirdPerson: false)) return true;
    final afterVowel = isVowel(cursor.last.codeUnitAt(0));
    final templates = afterVowel
        ? const ['m', 'n', 'sI', 'mIz', 'nIz']
        : const ['Im', 'In', 'I', 'ImIz', 'InIz'];
    for (final template in templates) {
      final next = _apply(cursor, template);
      if (next == null) continue;
      final third = template == 'sI' || template == 'I';
      if (_done(next) || _case(next, thirdPerson: third)) return true;
    }
    return false;
  }

  bool _case(_Cursor cursor, {required bool thirdPerson}) {
    final List<String> templates;
    if (thirdPerson) {
      // After a third person possessive the cases take a "pronominal n".
      templates = const ['nI', 'nA', 'ndA', 'ndAn', 'nIn', 'ylA'];
    } else if (isVowel(cursor.last.codeUnitAt(0))) {
      templates = const ['yI', 'yA', 'DA', 'DAn', 'nIn', 'ylA'];
    } else {
      templates = const ['I', 'A', 'DA', 'DAn', 'In', 'lA'];
    }
    return templates.any((template) {
      final next = _apply(cursor, template);
      return next != null && _done(next);
    });
  }

  /// Matches one suffix template at [cursor]: `A` is a/e, `I` is ı/i/u/ü,
  /// `D` is d/t, anything else is literal.
  _Cursor? _apply(_Cursor cursor, String template) {
    var (:position, :last, :vowel) = cursor;
    if (position + template.length > rest.length) return null;

    for (var i = 0; i < template.length; i++) {
      final expected = switch (template[i]) {
        'A' => _backVowels.contains(vowel) ? 'a' : 'e',
        'I' => switch (vowel) {
            'a' || 'ı' || 'â' => 'ı',
            'e' || 'i' || 'î' => 'i',
            'o' || 'u' || 'û' => 'u',
            _ => 'ü',
          },
        'D' => _voiceless.contains(last) ? 't' : 'd',
        final literal => literal,
      };
      final actual = rest[position];
      final same = actual == expected ||
          (lenient &&
              foldUnit(actual.codeUnitAt(0)) ==
                  foldUnit(expected.codeUnitAt(0)));
      if (!same) return null;

      position++;
      last = expected;
      if (isVowel(expected.codeUnitAt(0))) vowel = expected;
    }
    return (position: position, last: last, vowel: vowel);
  }
}

/// [stem] with its final consonant softened, or null when it cannot soften.
///
/// `p→b`, `ç→c`, `t→d`, `nk→ng`, vowel+`k`→`ğ`. When [folded] is true the
/// stem is already folded, so `ğ` is written `g`.
String? softenedStem(String stem, {required bool folded}) {
  if (stem.length < 2) return null;
  final last = stem[stem.length - 1];
  final before = stem[stem.length - 2];
  final soft = switch (last) {
    'p' => 'b',
    'ç' => 'c',
    't' => 'd',
    'k' when before == 'n' => 'g',
    'k' when isVowel(before.codeUnitAt(0)) => folded ? 'g' : 'ğ',
    _ => null,
  };
  return soft == null ? null : '${stem.substring(0, stem.length - 1)}$soft';
}
