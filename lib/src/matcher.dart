/// Public matching and indexing entry points.
library;

import 'engine.dart';
import 'match.dart';
import 'options.dart';
import 'tokenizer.dart';

part 'index.dart';

/// Matches Turkish search queries against text.
class TurkishMatcher {
  /// Creates a matcher.
  ///
  /// [aliases] maps something a user may type to other words to search for, for
  /// example `{'tv': ['televizyon']}`. A key may have several words. Keys are
  /// compared with whole query words, aliases are applied once (not
  /// transitively) and work in one direction only.
  ///
  /// Throws [ArgumentError] when a key or a value contains no word.
  TurkishMatcher({
    this.options = const TurkishMatchOptions(),
    Map<String, List<String>> aliases = const {},
  }) {
    for (final entry in aliases.entries) {
      final key = _words(entry.key, 'alias key');
      if (key.length > _longestKey) _longestKey = key.length;
      _aliases.putIfAbsent(_keyOf(key), () => []).addAll([
        for (final value in entry.value) _words(value, 'alias value'),
      ]);
    }
  }

  /// The comparison rules.
  final TurkishMatchOptions options;

  final _aliases = <String, List<List<Token>>>{};
  var _longestKey = 0;

  /// Matches every word of [query] against [text].
  ///
  /// Returns null when a word does not match, or when [query] contains no word.
  TurkishMatch? match(String query, String text) =>
      matchDocument(_parse(query), [tokenize(text)], options);

  /// Whether [match] would return a result.
  bool matches(String query, String text) => match(query, text) != null;

  List<Token> _words(String phrase, String role) {
    final words = tokenize(phrase);
    if (words.isEmpty) {
      throw ArgumentError.value(phrase, 'aliases', 'The $role has no word');
    }
    return words;
  }

  String _keyOf(List<Token> words) =>
      words.map((w) => options.foldDiacritics ? w.folded : w.lower).join(' ');

  /// Splits the query into terms, preferring the longest alias key.
  List<Term> _parse(String query) {
    final words = tokenize(query);
    final terms = <Term>[];
    var i = 0;
    while (i < words.length) {
      var length = words.length - i;
      if (length > _longestKey) length = _longestKey;
      List<List<Token>>? alternatives;
      while (length > 0) {
        alternatives = _aliases[_keyOf(words.sublist(i, i + length))];
        if (alternatives != null) break;
        length--;
      }
      if (length == 0) length = 1;
      terms.add(
        (
          words: words.sublist(i, i + length),
          alternatives: alternatives ?? const [],
        ),
      );
      i += length;
    }
    return terms;
  }
}
