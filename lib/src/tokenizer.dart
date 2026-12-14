/// Splits normalized text into words.
library;

import 'normalize.dart';

/// One word of a text or query.
class Token {
  Token._(this.lower, this._starts, this._ends, this.apostrophe)
      : folded = foldLowercase(lower);

  /// The word in Turkish lowercase, without apostrophes.
  final String lower;

  /// [lower] with Turkish letters folded to ASCII. Same length as [lower].
  final String folded;

  /// Number of code units before the first apostrophe inside the word, or
  /// null when the word has none.
  final int? apostrophe;

  final List<int> _starts;
  final List<int> _ends;

  /// Whether the word was written with Turkish letters.
  bool get hasTurkishLetters => lower != folded;

  /// Source range covered by the first [length] code units of this word.
  ///
  /// The range is extended over combining marks, so that it never ends in the
  /// middle of a user-perceived character.
  ({int start, int end}) sourceRange(int length) {
    var last = length;
    while (last < lower.length) {
      final codePoint = lower.runeAt(last);
      if (!_isMark(codePoint)) break;
      last += codePoint > 0xFFFF ? 2 : 1;
    }
    return (start: _starts.first, end: _ends[last - 1]);
  }
}

final _letterOrNumber = RegExp(r'[\p{L}\p{N}]', unicode: true);
final _mark = RegExp(r'\p{M}', unicode: true);

bool _isMark(int codePoint) =>
    codePoint >= 0x300 && _mark.hasMatch(String.fromCharCode(codePoint));

bool _isLetterOrNumber(int codePoint) {
  if (codePoint < 0x80) {
    return (codePoint >= 0x61 && codePoint <= 0x7A) ||
        (codePoint >= 0x30 && codePoint <= 0x39) ||
        (codePoint >= 0x41 && codePoint <= 0x5A);
  }
  return _letterOrNumber.hasMatch(String.fromCharCode(codePoint));
}

bool _isApostrophe(int unit) =>
    unit == 0x27 ||
    unit == 0x2018 ||
    unit == 0x2019 ||
    unit == 0x02BC ||
    unit == 0xFF07;

/// Splits [source] into words.
///
/// A word is a run of letters, numbers and combining marks. An apostrophe
/// between two such characters stays inside the word and is remembered, because
/// Turkish uses it to separate suffixes from proper nouns (`İzmir'de`).
List<Token> tokenize(String source) {
  final text = normalize(source, forSearch: true);
  final lower = text.lower;
  final tokens = <Token>[];
  var units = <int>[];
  var starts = <int>[];
  var ends = <int>[];
  int? apostrophe;

  void flush() {
    if (units.isEmpty) return;
    tokens.add(
      Token._(String.fromCharCodes(units), starts, ends, apostrophe),
    );
    units = <int>[];
    starts = <int>[];
    ends = <int>[];
    apostrophe = null;
  }

  int codePointAt(int i) => lower.runeAt(i);

  var index = 0;
  while (index < lower.length) {
    final codePoint = codePointAt(index);
    final width = codePoint > 0xFFFF ? 2 : 1;

    final isWordPart = _isLetterOrNumber(codePoint) ||
        // A combining mark extends a word but cannot start one.
        (units.isNotEmpty && _isMark(codePoint));

    if (isWordPart) {
      for (var i = index; i < index + width; i++) {
        units.add(lower.codeUnitAt(i));
        starts.add(text.starts[i]);
        ends.add(text.ends[i]);
      }
    } else if (_isApostrophe(codePoint) &&
        units.isNotEmpty &&
        index + 1 < lower.length &&
        _isLetterOrNumber(codePointAt(index + 1))) {
      apostrophe ??= units.length;
    } else {
      flush();
    }
    index += width;
  }
  flush();
  return tokens;
}

extension on String {
  /// The code point starting at code unit [index].
  int runeAt(int index) {
    final high = codeUnitAt(index);
    if (high >= 0xD800 && high <= 0xDBFF && index + 1 < length) {
      final low = codeUnitAt(index + 1);
      if (low >= 0xDC00 && low <= 0xDFFF) {
        return 0x10000 + ((high - 0xD800) << 10) + (low - 0xDC00);
      }
    }
    return high;
  }
}
