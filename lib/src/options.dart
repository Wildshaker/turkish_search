/// How [TurkishMatcher] compares words.
///
/// The three length limits protect short words, which produce most false
/// positives.
class TurkishMatchOptions {
  /// Options for search-as-you-type: folding, prefixes and suffixes are on.
  const TurkishMatchOptions({
    this.foldDiacritics = true,
    this.matchPrefixes = true,
    this.minPrefixLength = 3,
    this.matchSuffixes = true,
    this.minStemLength = 3,
    this.softening = true,
    this.minSofteningStemLength = 4,
  })  : assert(minPrefixLength > 0),
        assert(minStemLength > 0),
        assert(minSofteningStemLength > 1);

  /// Whole words only: no prefix or suffix matching.
  const TurkishMatchOptions.exact({bool foldDiacritics = true})
      : this(
          foldDiacritics: foldDiacritics,
          matchPrefixes: false,
          matchSuffixes: false,
        );

  /// Treat `ç ğ ı ö ş ü â î û` like their ASCII counterparts.
  ///
  /// `İ` and `I` are always lowercased the Turkish way, with or without this.
  final bool foldDiacritics;

  /// Match a query word against the beginning of a longer text word.
  final bool matchPrefixes;

  /// Query words shorter than this never match as a prefix.
  final int minPrefixLength;

  /// Match a word against the same stem with noun suffixes, in either
  /// direction, and against the part before an apostrophe.
  final bool matchSuffixes;

  /// Stems shorter than this never take suffixes. An apostrophe marks a stem
  /// explicitly, so two letters are enough there (`TV'ler`).
  final int minStemLength;

  /// Allow final consonant softening (`simit` / `simidi`).
  final bool softening;

  /// Stems shorter than this never soften. Most one-syllable Turkish words
  /// keep their final consonant.
  final int minSofteningStemLength;
}
