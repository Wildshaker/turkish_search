/// Turkish-aware text search: casing, folding, conservative suffix matching,
/// ranking and highlight ranges.
///
/// Start with [TurkishIndex] for collections or [TurkishMatcher] for a single
/// string.
library;

export 'src/match.dart' show TurkishMatch, TurkishMatchKind, TurkishRange;
export 'src/matcher.dart' show TurkishHit, TurkishIndex, TurkishMatcher;
export 'src/normalize.dart' show foldTurkish, lowerTurkish;
export 'src/options.dart' show TurkishMatchOptions;
