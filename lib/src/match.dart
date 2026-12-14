/// A span of the original text, in UTF-16 code units like [String.substring]
/// and Flutter's `TextSpan`. [end] is exclusive.
typedef TurkishRange = ({int start, int end});

/// How a word matched. Declared from best to worst.
enum TurkishMatchKind {
  /// The whole word is the same.
  exact,

  /// Same stem, one side carries a recognised suffix.
  suffix,

  /// The query word is the beginning of the text word.
  prefix,
}

/// A successful match. Instances sort from most to least relevant.
class TurkishMatch implements Comparable<TurkishMatch> {
  /// Creates a match result.
  const TurkishMatch({
    required this.kind,
    required this.ranges,
    required this.usedAlias,
    required this.usedFolding,
    required this.usedKeywords,
    required this.isPhrase,
    required this.wordPosition,
    required this.unmatchedWordCount,
  });

  /// The weakest match kind among the query words.
  final TurkishMatchKind kind;

  /// Matched spans of the primary text, sorted and not overlapping.
  ///
  /// Empty when only keywords matched.
  final List<TurkishRange> ranges;

  /// Whether a caller-provided alias was needed.
  final bool usedAlias;

  /// Whether Turkish letters had to be folded to match.
  final bool usedFolding;

  /// Whether at least one query word matched only in the keywords.
  final bool usedKeywords;

  /// Whether the query words matched consecutive words in query order.
  final bool isPhrase;

  /// Index of the first matched word of the primary text, or its word count
  /// when nothing matched there.
  final int wordPosition;

  /// Number of words of the primary text that no query word matched.
  final int unmatchedWordCount;

  /// Orders by, in this priority: [kind], no alias, no folding, no keywords,
  /// phrase, earlier [wordPosition], fewer [unmatchedWordCount].
  @override
  int compareTo(TurkishMatch other) {
    int flag(bool value) => value ? 1 : 0;
    final differences = [
      kind.index - other.kind.index,
      flag(usedAlias) - flag(other.usedAlias),
      flag(usedFolding) - flag(other.usedFolding),
      flag(usedKeywords) - flag(other.usedKeywords),
      flag(other.isPhrase) - flag(isPhrase),
      wordPosition - other.wordPosition,
      unmatchedWordCount - other.unmatchedWordCount,
    ];
    return differences.firstWhere((d) => d != 0, orElse: () => 0);
  }

  @override
  String toString() => 'TurkishMatch(${kind.name}, $ranges)';
}
