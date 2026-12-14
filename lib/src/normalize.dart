/// Turkish-aware lowercasing and folding with a map back to source offsets.
library;

/// Lowercases [input] using Turkish casing rules: `I` becomes `ı` and `İ`
/// becomes `i`.
///
/// It also composes the decomposed forms of Turkish letters (for example `c`
/// followed by U+0327 becomes `ç`) and drops the soft hyphen, the word joiner
/// and the byte order mark. The result can therefore be shorter than [input].
/// Joiners and variation selectors are kept, because emoji and some scripts
/// need them. This is not a full Unicode normalization.
String lowerTurkish(String input) => normalize(input).lower;

/// [lowerTurkish], then replaces Turkish letters with their closest ASCII
/// letter: `ç→c`, `ğ→g`, `ı→i`, `ö→o`, `ş→s`, `ü→u`, `â→a`, `î→i`, `û→u`.
///
/// Other accented letters are left unchanged.
String foldTurkish(String input) => foldLowercase(normalize(input).lower);

/// Folds a string that has already been through [lowerTurkish].
///
/// The result has the same length as [lower], so offsets remain valid.
String foldLowercase(String lower) {
  final units = lower.codeUnits;
  return String.fromCharCodes([for (final unit in units) foldUnit(unit)]);
}

/// Folds a single lowercase code unit.
int foldUnit(int unit) => switch (unit) {
      0x00E7 => 0x63, // ç
      0x011F => 0x67, // ğ
      0x0131 => 0x69, // ı
      0x00F6 => 0x6F, // ö
      0x015F => 0x73, // ş
      0x00FC => 0x75, // ü
      0x00E2 => 0x61, // â
      0x00EE => 0x69, // î
      0x00FB => 0x75, // û
      _ => unit,
    };

/// Lowercased text plus, for every UTF-16 code unit of it, the range of the
/// source string that produced that unit.
class NormalizedText {
  /// Creates a normalized text. All three have the same length.
  NormalizedText(this.lower, this.starts, this.ends);

  /// The lowercased text.
  final String lower;

  /// Start offset in the source of each code unit of [lower].
  final List<int> starts;

  /// End offset (exclusive) in the source of each code unit of [lower].
  final List<int> ends;
}

/// Combining mark -> base letter -> composed letter, for Turkish letters only.
const _compositions = <int, Map<int, int>>{
  0x0327: {0x63: 0x00E7, 0x43: 0x00C7, 0x73: 0x015F, 0x53: 0x015E},
  0x0306: {0x67: 0x011F, 0x47: 0x011E},
  0x0308: {0x6F: 0x00F6, 0x4F: 0x00D6, 0x75: 0x00FC, 0x55: 0x00DC},
  // `i` + dot above appears when a non-Turkish lowercasing was applied to `İ`.
  0x0307: {0x49: 0x0130, 0x69: 0x69},
  0x0302: {
    0x61: 0x00E2,
    0x41: 0x00C2,
    0x69: 0x00EE,
    0x49: 0x00CE,
    0x75: 0x00FB,
    0x55: 0x00DB,
  },
};

/// Soft hyphen, word joiner and byte order mark, which are never visible.
bool _isInvisible(int codePoint) =>
    codePoint == 0x00AD || codePoint == 0x2060 || codePoint == 0xFEFF;

/// Zero width joiners and variation selectors. They change how their
/// neighbours are drawn, so only searching ignores them.
bool _isShaping(int codePoint) =>
    codePoint == 0x200C ||
    codePoint == 0x200D ||
    codePoint == 0xFE0E ||
    codePoint == 0xFE0F;

/// Lowercases [source] and records where every output code unit came from.
///
/// With [forSearch], joiners and variation selectors are dropped as well.
NormalizedText normalize(String source, {bool forSearch = false}) {
  final units = <int>[];
  final starts = <int>[];
  final ends = <int>[];
  var index = 0;

  while (index < source.length) {
    final start = index;
    var codePoint = source.codeUnitAt(index++);
    if (codePoint >= 0xD800 && codePoint <= 0xDBFF && index < source.length) {
      final low = source.codeUnitAt(index);
      if (low >= 0xDC00 && low <= 0xDFFF) {
        codePoint = 0x10000 + ((codePoint - 0xD800) << 10) + (low - 0xDC00);
        index++;
      }
    }
    if (_isInvisible(codePoint) || (forSearch && _isShaping(codePoint))) {
      continue;
    }

    if (index < source.length) {
      final composed = _compositions[source.codeUnitAt(index)]?[codePoint];
      if (composed != null) {
        codePoint = composed;
        index++;
      }
    }

    void emit(int unit) {
      units.add(unit);
      starts.add(start);
      ends.add(index);
    }

    if (codePoint == 0x49) {
      emit(0x0131); // I -> ı
    } else if (codePoint == 0x0130) {
      emit(0x69); // İ -> i, explicit because platforms disagree here
    } else if (codePoint < 0x80) {
      final upper = codePoint >= 0x41 && codePoint <= 0x5A;
      emit(upper ? codePoint + 32 : codePoint);
    } else {
      String.fromCharCode(codePoint).toLowerCase().codeUnits.forEach(emit);
    }
  }

  return NormalizedText(String.fromCharCodes(units), starts, ends);
}
