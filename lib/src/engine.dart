/// Word, query and document matching. Internal to the package.
library;

import 'match.dart';
import 'options.dart';
import 'suffix.dart';
import 'tokenizer.dart';

/// One part of a query: its own words, or any of the alias replacements.
typedef Term = ({List<Token> words, List<List<Token>> alternatives});

/// How one query word matched one text word.
typedef _WordMatch = ({TurkishMatchKind kind, int length, bool folded});

/// A [_WordMatch] plus where it was found.
typedef _Found = ({_WordMatch match, int field, int word});

/// The chosen matches for one [Term].
typedef _TermMatch = ({List<_Found> found, bool alias});

/// Compares a query word with a text word.
_WordMatch? _matchWord(Token query, Token text, TurkishMatchOptions options) {
  final folding = options.foldDiacritics;
  final q = folding ? query.folded : query.lower;
  final t = folding ? text.folded : text.lower;
  // Every kind of match requires the same first character.
  if (q.codeUnitAt(0) != t.codeUnitAt(0)) return null;

  _WordMatch result(
    TurkishMatchKind kind,
    int length, {
    bool relaxed = false,
  }) =>
      (
        kind: kind,
        length: length,
        folded: relaxed || _reliesOnFolding(query, text),
      );

  if (q == t) return result(TurkishMatchKind.exact, t.length);

  if (options.matchSuffixes) {
    final head = _beforeApostrophe(text, t);
    if (head == q) {
      return result(TurkishMatchKind.suffix, text.apostrophe!);
    }

    // The query word is the inflected side.
    if (_beforeApostrophe(query, q) == t ||
        _isInflection(
          stem: t,
          word: q,
          wordLower: query.lower,
          stemLower: text.lower,
          lenient: false,
          options: options,
        )) {
      return result(TurkishMatchKind.suffix, t.length);
    }
    // Reading `i` as `ı`, or `u` as `ü`, is a form of folding and is
    // reported as such, so that it ranks below a correctly spelled suffix.
    if (folding &&
        !query.hasTurkishLetters &&
        _isInflection(
          stem: t,
          word: q,
          wordLower: query.lower,
          stemLower: text.lower,
          lenient: true,
          options: options,
        )) {
      return result(TurkishMatchKind.suffix, t.length, relaxed: true);
    }

    // The text word is the inflected side. An apostrophe in it shows where
    // its stem ends, so a longer query word is not one of its stems.
    if ((head == null || q.length <= head.length) &&
        _isInflection(
          stem: q,
          word: t,
          wordLower: text.lower,
          stemLower: null,
          lenient: false,
          options: options,
        )) {
      return result(TurkishMatchKind.suffix, t.length);
    }
  }

  if (options.matchPrefixes &&
      q.length >= options.minPrefixLength &&
      t.startsWith(q)) {
    return result(TurkishMatchKind.prefix, q.length);
  }
  return null;
}

String? _beforeApostrophe(Token token, String spelled) {
  final at = token.apostrophe;
  return at == null || at < 2 ? null : spelled.substring(0, at);
}

/// Whether [word] is [stem] followed by noun suffixes.
///
/// Vowel harmony is decided by the stem as spelled in the searched text:
/// [stemLower] when the text is the stem, otherwise the start of [wordLower]
/// (in that case [wordLower] is the text).
bool _isInflection({
  required String stem,
  required String word,
  required String wordLower,
  required String? stemLower,
  required bool lenient,
  required TurkishMatchOptions options,
}) {
  if (stem.length < options.minStemLength || word.length <= stem.length) {
    return false;
  }
  // Softening changes only the last letter of a stem, so everything before it
  // has to agree. This rejects most words without creating any string.
  for (var i = 0; i < stem.length - 1; i++) {
    if (word.codeUnitAt(i) != stem.codeUnitAt(i)) return false;
  }
  final rest = wordLower.substring(stem.length);
  final spelledStem = stemLower ?? wordLower.substring(0, stem.length);

  if (word.startsWith(stem)) {
    return isSuffixChain(rest, spelledStem, lenient: lenient);
  }
  if (!options.softening || stem.length < options.minSofteningStemLength) {
    return false;
  }
  final soft = softenedStem(stem, folded: options.foldDiacritics);
  // A consonant only softens before a vowel.
  return soft != null &&
      word.startsWith(soft) &&
      isVowel(rest.codeUnitAt(0)) &&
      isSuffixChain(rest, spelledStem, lenient: lenient);
}

bool _reliesOnFolding(Token query, Token text) {
  final length = query.lower.length < text.lower.length
      ? query.lower.length
      : text.lower.length;
  for (var i = 0; i < length; i++) {
    if (query.lower[i] != text.lower[i] && query.folded[i] == text.folded[i]) {
      return true;
    }
  }
  return false;
}

/// Finds the best text word for [word]. `fields[0]` is the primary text.
_Found? _findWord(
  Token word,
  List<List<Token>> fields,
  Set<(int, int)> used,
  TurkishMatchOptions options,
) {
  _Found? best;
  List<int>? bestKey;
  for (var f = 0; f < fields.length; f++) {
    for (var w = 0; w < fields[f].length; w++) {
      final match = _matchWord(word, fields[f][w], options);
      if (match == null) continue;
      final key = [
        match.kind.index,
        match.folded ? 1 : 0,
        f == 0 ? 0 : 1,
        used.contains((f, w)) ? 1 : 0,
        f,
        w,
      ];
      if (bestKey == null || _compareKeys(key, bestKey) < 0) {
        best = (match: match, field: f, word: w);
        bestKey = key;
      }
    }
  }
  return best;
}

int _compareKeys(List<int> a, List<int> b) {
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return a[i] - b[i];
  }
  return 0;
}

_TermMatch? _matchTerm(
  Term term,
  List<List<Token>> fields,
  Set<(int, int)> used,
  TurkishMatchOptions options,
) {
  List<_Found>? findAll(List<Token> words) {
    final found = <_Found>[];
    // The words of one term spread over the text like separate terms do.
    final taken = words.length == 1 ? used : {...used};
    for (final word in words) {
      final match = _findWord(word, fields, taken, options);
      if (match == null) return null;
      found.add(match);
      if (words.length > 1) taken.add((match.field, match.word));
    }
    return found;
  }

  int worst(List<_Found> found) =>
      found.map((f) => f.match.kind.index).reduce((a, b) => a > b ? a : b);

  final direct = findAll(term.words);
  var best = direct == null ? null : (found: direct, alias: false);
  for (final alternative in term.alternatives) {
    final found = findAll(alternative);
    if (found == null) continue;
    // An alias only wins when it matches better than what was typed.
    if (best == null || worst(found) < worst(best.found)) {
      best = (found: found, alias: true);
    }
  }
  return best;
}

/// Matches every term of a query against the fields of one document.
TurkishMatch? matchDocument(
  List<Term> terms,
  List<List<Token>> fields,
  TurkishMatchOptions options,
) {
  if (terms.isEmpty) return null;

  final used = <(int, int)>{};
  final found = <_Found>[];
  var alias = false;
  for (final term in terms) {
    final match = _matchTerm(term, fields, used, options);
    if (match == null) return null;
    alias = alias || match.alias;
    for (final word in match.found) {
      found.add(word);
      used.add((word.field, word.word));
    }
  }

  var kind = TurkishMatchKind.exact;
  var folded = false;
  var keywords = false;
  var phrase = true;
  final ranges = <TurkishRange>[];
  final primaryWords = <int>{};
  for (var i = 0; i < found.length; i++) {
    final (:match, :field, :word) = found[i];
    if (match.kind.index > kind.index) kind = match.kind;
    folded = folded || match.folded;
    if (field == 0) {
      primaryWords.add(word);
      ranges.add(fields[0][word].sourceRange(match.length));
    } else {
      keywords = true;
    }
    if (i > 0) {
      final previous = found[i - 1];
      phrase = phrase && previous.field == field && previous.word + 1 == word;
    }
  }

  final wordCount = fields[0].length;
  return TurkishMatch(
    kind: kind,
    ranges: List.unmodifiable(_merge(ranges)),
    usedAlias: alias,
    usedFolding: folded,
    usedKeywords: keywords,
    isPhrase: phrase,
    wordPosition: primaryWords.isEmpty
        ? wordCount
        : primaryWords.reduce((a, b) => a < b ? a : b),
    unmatchedWordCount: wordCount - primaryWords.length,
  );
}

List<TurkishRange> _merge(List<TurkishRange> ranges) {
  if (ranges.length < 2) return ranges;
  ranges.sort((a, b) => a.start - b.start);
  final merged = <TurkishRange>[ranges.first];
  for (final range in ranges.skip(1)) {
    final last = merged.last;
    if (range.start > last.end) {
      merged.add(range);
    } else if (range.end > last.end) {
      merged[merged.length - 1] = (start: last.start, end: range.end);
    }
  }
  return merged;
}
