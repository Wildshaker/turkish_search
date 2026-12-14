# turkish_search

Turkish-aware text search for Dart and Flutter, with no runtime dependencies.

> **Initial release (0.1.0).** The API may still change.

Türkçe belge: [doc/README.tr.md](doc/README.tr.md)

## The problem

Plain string comparison fails on Turkish text:

- `'IŞIK'.toLowerCase()` gives `işik`, not `ışık`.
- A user typing `cilek` expects to find `Çilek`.
- `simit` and `simidi`, or `gözlük` and `gözlüğü`, are the same word with a
  suffix.
- Lowercasing or folding first and searching afterwards loses the positions
  needed to highlight the original text.

This package handles those cases with a small set of predictable rules. It is
**not** a morphological analyser, a stemmer or a typo-tolerant search engine.

## Installation

```sh
dart pub add turkish_search     # or: flutter pub add turkish_search
```

The package is **not published on pub.dev yet**, so that command does not work
for now. Depend on the Git repository instead:

```yaml
dependencies:
  turkish_search:
    git:
      url: https://github.com/Wildshaker/turkish_search.git
```

The package is pure Dart. It declares Dart 3.0 as its minimum and has been
tested with Dart 3.11.5.

## Quick start

```dart
import 'package:turkish_search/turkish_search.dart';

final matcher = TurkishMatcher();

matcher.matches('cilek', 'Çilek');        // true
matcher.matches('izmir', "İzmir'de");     // true
matcher.match('simidi', 'Susamlı simit')!.kind;  // TurkishMatchKind.suffix
```

Searching a collection of your own objects:

```dart
final index = TurkishIndex<Product>(
  products,
  text: (p) => p.name,          // displayed and highlighted
  keywords: (p) => p.tags,      // optional, searched but not highlighted
);

for (final hit in index.search('gozluk', limit: 10)) {
  print('${hit.item.name}: ${hit.match.kind.name} ${hit.match.ranges}');
}
```

A runnable version is in [example/main.dart](example/main.dart).

## Turkish characters

```dart
lowerTurkish('IŞIK İZMİR');      // 'ışık izmir'
foldTurkish('İstanbul Şişli');   // 'istanbul sisli'
```

`I` always lowercases to `ı` and `İ` to `i`, on every platform. With folding
(the default), `ç ğ ı ö ş ü â î û` compare equal to `c g i o s u a i u`, so
`IZMIR` also finds `İzmir`. With `foldDiacritics: false`, only the exact
Turkish letters match and `IZMIR` does not find `İzmir`.

Both functions also compose decomposed Turkish letters (`c` + U+0327 → `ç`) and
drop the soft hyphen, word joiner and byte order mark. Emoji sequences are kept
as they are; searching ignores their joiners and variation selectors.

Folding can join different words: `su` also finds `Şu`, and `ask` finds `Aşk`.
Matches that needed folding rank below matches that did not
(`match.usedFolding`).

## Matching

Every word of the query has to match some word of the text, in any order. A
word matches in one of three ways, listed from best to worst:

| Kind | Meaning | Example (query → text) |
| --- | --- | --- |
| `exact` | the same word | `cilek` → `Çilek` |
| `suffix` | same stem, one side inflected | `simit` → `simidi` |
| `prefix` | query is the start of the word | `çil` → `Çilek` |

The first character always has to be the same. Nothing matches in the middle of
a word. A repeated query word may match the same text word again: `kalem kalem`
finds `Kalem`. Words are assigned one at a time, in query order.

### Short words and exact matching

With the default options `bal` **does** find `Balık`, as a prefix, ranked below
`Süzme bal`. If that is not wanted:

```dart
final exactOnly = TurkishMatcher(options: const TurkishMatchOptions.exact());
exactOnly.matches('bal', 'Balık');   // false

// Keep suffixes, drop prefixes: 'bal' still does not find 'Balık'.
TurkishMatcher(options: const TurkishMatchOptions(matchPrefixes: false));
```

### Suffixes

Suffix matching is deliberately limited to noun inflection, in the order
*plural + possessive + case*:

- plural `-lar/-ler`
- possessive `-m, -n, -(s)ı, -mız, -nız` and their vowel-harmony forms
- case `-(y)ı, -(y)a, -da/-ta, -dan/-tan, -(n)ın, -(y)la`, with the *n* used
  after a third-person possessive (`bahçesinde`)

Vowel harmony and `d/t` assimilation are checked, so `Balina` is not treated as
an inflected form of `bal` (it can still match as a prefix). Matching works in both directions (`kitap` ↔ `kitabı`), but not when
both sides carry different suffixes (`kalemler` does not find `kalemi`).

**Consonant softening** is applied before a vowel for stems of four letters or
more: `p→b` (`kitabı`), `ç→c` (`ağacı`), `t→d` (`simidi`), `k→ğ` (`gözlüğü`),
`nk→ng` (`rengi`). Shorter stems are left alone, because most keep their
consonant.

**Apostrophes:** `İzmir'de` is one word, `izmirde`, and `izmir` matches the part
before the apostrophe. The part after it is never a word of its own. The
apostrophe also shows where the stem ends, so `alin` is not read as a stem of
`Ali'nin` (it can still match as a prefix).

**Typing without Turkish letters:** if a query word has no Turkish letter, its
suffix vowels are matched leniently, so `gozlugu` finds `Gözlük` and `arabasi`
finds `Araba`. Such a match counts as folded and ranks below a correctly spelled
one. The leniency applies to the query only: in text written without Turkish
letters, `kitap` does not find `Kitabi`.

### Options

| Option | Default | Effect |
| --- | --- | --- |
| `foldDiacritics` | `true` | treat Turkish letters like ASCII ones |
| `matchPrefixes` | `true` | allow prefix matches |
| `minPrefixLength` | `3` | shorter query words never match as a prefix |
| `matchSuffixes` | `true` | allow suffix and apostrophe matches |
| `minStemLength` | `3` | shorter stems take no suffixes (two letters are enough before an apostrophe) |
| `softening` | `true` | allow consonant softening |
| `minSofteningStemLength` | `4` | shorter stems never soften |

`TurkishMatchOptions.exact()` turns prefixes and suffixes off.

## Aliases

The caller supplies the synonyms; the package ships no dictionary.

```dart
final matcher = TurkishMatcher(aliases: {
  'tv': ['televizyon'],
  'cep tel': ['akıllı telefon'],
});
matcher.matches('tv', 'Televizyon sehpası');   // true
```

Keys are compared with whole query words, the longest key wins, aliases are not
applied transitively, and they work in one direction (`televizyon` does not find
`TV`). An inflected query word such as `tvler` does not trigger the key `tv`.
The typed words win unless an alias gives a better match kind; among equally good
values, the first one is used. A key or value without any word throws
`ArgumentError`.

## Ranking and highlighting

Results are ordered by, in this priority:

1. weakest match kind among the query words (`exact`, `suffix`, `prefix`)
2. no alias needed
3. no folding needed
4. matched in the primary text rather than in keywords
5. query words appear consecutively and in order
6. earlier position of the first matched word
7. fewer unmatched words

Items that are still equal keep their original order, so the same search always
gives the same list. There is no numeric score.

`match.ranges` are `(start, end)` offsets into the **original** string, in
UTF-16 code units, with `end` exclusive, as used by `String.substring` and
Flutter. They are sorted, do not overlap, and never split a surrogate pair or
separate a letter from its combining mark. A prefix match covers only the typed
part. A suffix match covers the whole word, or the part before the apostrophe
when only that part was searched for.

```dart
// Flutter
TextSpan highlight(String text, List<TurkishRange> ranges, TextStyle style) {
  final spans = <TextSpan>[];
  var end = 0;
  for (final range in ranges) {
    spans.add(TextSpan(text: text.substring(end, range.start)));
    spans.add(
      TextSpan(text: text.substring(range.start, range.end), style: style),
    );
    end = range.end;
  }
  spans.add(TextSpan(text: text.substring(end)));
  return TextSpan(children: spans);
}
```

## API

| Symbol | Purpose |
| --- | --- |
| `foldTurkish`, `lowerTurkish` | normalise a string |
| `TurkishMatchOptions` | matching rules |
| `TurkishMatcher` | `match(query, text)`, `matches(query, text)`, aliases |
| `TurkishMatch`, `TurkishMatchKind`, `TurkishRange` | result and highlight spans |
| `TurkishIndex<T>` | `search(query, limit:)` over a collection |
| `TurkishHit<T>` | `item`, `text`, `match` |

`TurkishIndex` is a snapshot: build a new one when the data changes. A query
without any word returns nothing.

## What is not supported

No suffix match is made for any of the following. Under the default options some
of them still appear as **prefix** matches.

| Case | Example | Default options |
| --- | --- | --- |
| vowel dropping | `burun` → `burnu`, `ağız` → `ağzı` | no match |
| consonant doubling | `hak` → `hakkı` | prefix |
| harmony-breaking loanwords | `saat` → `saati`, `rol` → `rolü` | prefix |
| softened loanwords of that kind | `kalp` → `kalbi` | no match |
| irregular stems | `su` → `suyu` | no match |
| verb inflection | `gel` → `geliyor` | prefix |
| derivation (`-lı, -sız, -lık, -cı`) | `tuz` → `tuzlu` | prefix |
| the suffix `-ki` | `kapıdaki` → `kapı` | no match |
| stems under three letters | `ev` → `evde` (`Ev'de` does match) | no match |
| `ı` suffix typed as `i` in the text | `kitap` → `Kitabi` | no match |

Also not supported: typo tolerance, fuzzy or substring search, stop words, and
full Unicode normalisation. Only the decomposed forms of Turkish letters are
composed; other accented letters must use the same form in query and text.
Punctuation is ignored, so `C++` is searched as `c`, and `eposta` does not find
`e-posta`.

### Possible false positives

The package has no dictionary, so it cannot know that two words are unrelated:

- `kar` finds `kara` and `karı`; `bal` finds `balın`.
- With folding, `saç` finds `sacı` and `su` finds `Şu`.
- `balina` (whale) can also be `balına` typed without Turkish letters, so it finds
  `Bal` after the real `Balina` matches. Likewise `cami` (mosque) finds `Cam`
  (glass).

These are kept on purpose. Without a dictionary they cannot be told apart from
wanted matches such as `kar` → `karı` or `arabasi` → `Araba`.

Raising `minStemLength`, turning folding off, or using
`TurkishMatchOptions.exact()` trades recall for precision.

## Performance

Measured with [benchmark/search_benchmark.dart](benchmark/search_benchmark.dart)
on synthetic names of three words and a number (fixed seed), searching seven
queries with `limit: 20`. Each value is a median; the ranges cover all queries
over JIT and AOT runs.

| Items | Build the index | One search |
| --- | --- | --- |
| 100 | 0.4 – 1.1 ms | 0.01 – 0.1 ms |
| 1,000 | 4 – 4.2 ms | 0.08 – 0.7 ms |
| 10,000 | 65 – 76 ms | 2 – 10 ms |

Environment: Dart 3.11.5 (windows_x64), Windows 11, AMD Ryzen AI 5 340, 31 GB
RAM, laptop on battery power. Timings on this machine varied by a few
milliseconds between sessions. Phones and browsers will differ; measure with your
own data.

Every search scans every item; there is no inverted index. Longer texts cost
proportionally more. For large collections use a database or a search engine.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Reports of wrong matches and missed
matches are especially useful when they include the query, the text and the
options.

## License

MIT, see [LICENSE](LICENSE).
