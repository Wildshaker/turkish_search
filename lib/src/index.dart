part of 'matcher.dart';

/// One search result of a [TurkishIndex].
class TurkishHit<T> {
  /// Creates a hit.
  const TurkishHit({
    required this.item,
    required this.text,
    required this.match,
  });

  /// The indexed object.
  final T item;

  /// The primary text of [item]. [TurkishMatch.ranges] refer to it.
  final String text;

  /// How [item] matched.
  final TurkishMatch match;

  @override
  String toString() => 'TurkishHit($text, $match)';
}

/// A searchable, immutable snapshot of a collection.
///
/// Texts are prepared once, so repeated searches do not process them again.
/// Searching scans every item; there is no inverted index. Build a new index
/// when the collection changes.
class TurkishIndex<T> {
  /// Indexes [items].
  ///
  /// [text] is the primary, displayed text. [keywords] are extra strings that
  /// can also satisfy query words, such as categories or per-item aliases.
  TurkishIndex(
    Iterable<T> items, {
    required String Function(T item) text,
    Iterable<String> Function(T item)? keywords,
    TurkishMatcher? matcher,
  }) : matcher = matcher ?? TurkishMatcher() {
    for (final item in items) {
      final primary = text(item);
      _entries.add((
        item: item,
        text: primary,
        fields: [
          tokenize(primary),
          if (keywords != null)
            for (final keyword in keywords(item)) tokenize(keyword),
        ],
      ));
    }
  }

  /// The rules and aliases used by [search].
  final TurkishMatcher matcher;

  final _entries = <({T item, String text, List<List<Token>> fields})>[];

  /// Number of indexed items.
  int get length => _entries.length;

  /// Items matching every word of [query], most relevant first.
  ///
  /// Items with equally relevant matches keep their original order. A query
  /// without any word returns an empty list. [limit] caps the number of
  /// results; it must not be negative.
  List<TurkishHit<T>> search(String query, {int? limit}) {
    if (limit != null) RangeError.checkNotNegative(limit, 'limit');
    final terms = matcher._parse(query);
    if (terms.isEmpty || limit == 0) return [];

    final found = <(int, TurkishHit<T>)>[];
    for (var i = 0; i < _entries.length; i++) {
      final entry = _entries[i];
      final match = matchDocument(terms, entry.fields, matcher.options);
      if (match == null) continue;
      found.add(
        (i, TurkishHit(item: entry.item, text: entry.text, match: match)),
      );
    }
    found.sort((a, b) {
      final relevance = a.$2.match.compareTo(b.$2.match);
      // List.sort is not stable, so break ties by the original position.
      return relevance != 0 ? relevance : a.$1 - b.$1;
    });
    return [
      for (final (_, hit) in found.take(limit ?? found.length)) hit,
    ];
  }
}
