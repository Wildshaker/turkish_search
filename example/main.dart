import 'package:turkish_search/turkish_search.dart';

/// A made-up catalogue entry.
class Product {
  const Product(this.name, {this.tags = const []});

  final String name;
  final List<String> tags;
}

const products = [
  Product('Çilek reçeli', tags: ['kahvaltı']),
  Product('Taze çilek', tags: ['meyve']),
  Product('Susamlı simit', tags: ['fırın']),
  Product('Güneş gözlüğü', tags: ['aksesuar']),
  Product('Fındık ezmesi', tags: ['kahvaltı']),
  Product('Balık tava', tags: ['yemek']),
  Product('Süzme bal', tags: ['kahvaltı']),
  Product('Televizyon sehpası', tags: ['mobilya']),
];

/// Wraps the matched parts of [text] in brackets. In Flutter the same ranges
/// can be turned into `TextSpan`s.
String highlight(String text, List<TurkishRange> ranges) {
  final result = StringBuffer();
  var end = 0;
  for (final range in ranges) {
    result
      ..write(text.substring(end, range.start))
      ..write('[${text.substring(range.start, range.end)}]');
    end = range.end;
  }
  result.write(text.substring(end));
  return result.toString();
}

void main() {
  final index = TurkishIndex<Product>(
    products,
    text: (product) => product.name,
    keywords: (product) => product.tags,
    matcher: TurkishMatcher(
      aliases: {
        'tv': ['televizyon'],
      },
    ),
  );

  const queries = [
    'cilek',
    'simidi',
    'gozluk',
    'findik',
    'bal',
    'kahvalti bal',
    'tv',
  ];
  for (final query in queries) {
    print('$query:');
    for (final hit in index.search(query, limit: 3)) {
      print(
        '  ${highlight(hit.text, hit.match.ranges)}  (${hit.match.kind.name})',
      );
    }
  }

  final exactOnly = TurkishMatcher(options: const TurkishMatchOptions.exact());
  print('exact only, "bal" in "Balık": ${exactOnly.matches('bal', 'Balık')}');
  print('foldTurkish: ${foldTurkish('İstanbul Şişli')}');
  print('lowerTurkish: ${lowerTurkish('IŞIK İZMİR')}');
}
