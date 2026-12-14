# turkish_search

Dart ve Flutter için Türkçeye uygun metin arama. Çalışma zamanı bağımlılığı
yoktur.

> **İlk sürüm (0.1.0).** API henüz değişebilir.

English documentation: [README.md](../README.md)

## Hangi sorunu çözer?

Düz metin karşılaştırması Türkçede yetmez:

- `'IŞIK'.toLowerCase()` sonucu `ışık` değil `işik` olur.
- `cilek` yazan kullanıcı `Çilek` bulmayı bekler.
- `simit` ile `simidi`, `gözlük` ile `gözlüğü` aynı sözcüğün biçimleridir.
- Metni önce küçültüp sonra aramak, özgün metni vurgulamak için gereken
  konumları kaybettirir.

Paket bunları az sayıda, öngörülebilir kuralla çözer. Bir biçimbilim
çözümleyicisi, kök bulucu veya yazım hatasına dayanıklı arama motoru
**değildir**.

## Kurulum

```sh
dart pub add turkish_search     # veya: flutter pub add turkish_search
```

Paket **henüz pub.dev'de yayımlanmadı**; bu komut şimdilik çalışmaz. Bunun yerine
Git deposuna bağımlılık ekleyin:

```yaml
dependencies:
  turkish_search:
    git:
      url: https://github.com/Wildshaker/turkish_search.git
```

Paket saf Dart'tır. Alt sınır olarak Dart 3.0 bildirir; Dart 3.11.5 ile
denenmiştir.

## Hızlı başlangıç

```dart
import 'package:turkish_search/turkish_search.dart';

final matcher = TurkishMatcher();
matcher.matches('cilek', 'Çilek');     // true
matcher.matches('izmir', "İzmir'de");  // true
matcher.match('simidi', 'Susamlı simit')!.kind;  // TurkishMatchKind.suffix
```

Kendi nesnelerinizde arama:

```dart
final index = TurkishIndex<Urun>(
  urunler,
  text: (u) => u.ad,              // gösterilen ve vurgulanan metin
  keywords: (u) => u.etiketler,   // aranır, vurgulanmaz
);

for (final sonuc in index.search('gozluk', limit: 10)) {
  print('${sonuc.item.ad}: ${sonuc.match.kind.name} ${sonuc.match.ranges}');
}
```

Çalıştırılabilir örnek: [example/main.dart](../example/main.dart).

## Türkçe harfler

```dart
lowerTurkish('IŞIK İZMİR');      // 'ışık izmir'
foldTurkish('İstanbul Şişli');   // 'istanbul sisli'
```

`I` her platformda `ı`, `İ` ise `i` olur. Varsayılan olarak `ç ğ ı ö ş ü â î û`
harfleri `c g i o s u a i u` ile eş sayılır; `IZMIR` da `İzmir`i bulur.
`foldDiacritics: false` ile yalnızca doğru Türkçe harfler eşleşir.

İki işlev de ayrık yazılmış Türkçe harfleri birleştirir ve yumuşak tire, sözcük
birleştirici ile BOM karakterlerini atar. Emoji dizileri olduğu gibi kalır;
arama sırasında birleştiricileri ve biçim seçicileri yok sayılır.

Sadeleştirme farklı sözcükleri birleştirebilir: `su`, `Şu`yu da bulur.
Sadeleştirme gerektiren sonuçlar daha alta sıralanır (`match.usedFolding`).

## Eşleştirme

Sorgudaki her sözcük metindeki bir sözcükle eşleşmelidir; sıra önemli değildir.

| Tür | Anlamı | Örnek (sorgu → metin) |
| --- | --- | --- |
| `exact` | aynı sözcük | `cilek` → `Çilek` |
| `suffix` | aynı kök, bir taraf ekli | `simit` → `simidi` |
| `prefix` | sorgu sözcüğün başı | `çil` → `Çilek` |

İlk karakter her zaman aynı olmalıdır; sözcük ortasından eşleşme yoktur.
Yinelenen sorgu sözcüğü aynı metin sözcüğüne yeniden eşleşebilir:
`kalem kalem`, `Kalem`i bulur. Sözcükler sorgu sırasıyla tek tek eşlenir.

**Kısa sözcükler:** Varsayılan ayarlarla `bal`, `Balık`ı önek olarak bulur ve
`Süzme bal`ın altına sıralar. İstenmiyorsa `TurkishMatchOptions.exact()` veya
`TurkishMatchOptions(matchPrefixes: false)` kullanın.

**Ekler:** Yalnızca ad çekimi tanınır, *çoğul + iyelik + hâl* sırasıyla:

- çoğul `-lar/-ler`
- iyelik `-m, -n, -(s)ı, -mız, -nız` ve ünlü uyumlu biçimleri
- hâl `-(y)ı, -(y)a, -da/-ta, -dan/-tan, -(n)ın, -(y)la`; üçüncü kişi
  iyeliğinden sonra araya *n* girer (`bahçesinde`)

Ünlü uyumu ve `d/t` benzeşmesi denetlenir; `Balina`, `bal`ın ekli biçimi
sayılmaz (yine de önek olarak eşleşebilir). İki yönde de çalışır, ama iki taraf
da farklı ek taşıyorsa eşleşmez (`kalemler`, `kalemi`yi bulmaz).

**Ünsüz yumuşaması:** Dört harf ve üzeri köklerde, ünlüden önce: `p→b`
(`kitabı`), `ç→c` (`ağacı`), `t→d` (`simidi`), `k→ğ` (`gözlüğü`), `nk→ng`
(`rengi`).

**Kesme işareti:** `İzmir'de` tek sözcüktür; `izmir` kesmeden önceki kısımla
eşleşir, sonraki kısım ayrı sözcük sayılmaz. Kesme kökün bittiği yeri de
gösterir: `alin`, `Ali'nin`in kökü sayılmaz (önek olarak eşleşebilir).

**Türkçe harfsiz yazım:** Bir sorgu sözcüğünde hiç Türkçe harf yoksa ek
ünlüleri esnek karşılaştırılır: `gozlugu`, `Gözlük`ü; `arabasi`, `Araba`yı
bulur. Bu eşleşme sadeleştirilmiş sayılır ve doğru yazılmış olanın altına
sıralanır. Esneklik yalnızca sorgu içindir: Türkçe harfsiz yazılmış bir metinde
`kitap`, `Kitabi`yi bulmaz.

### Ayarlar

| Ayar | Varsayılan | Etkisi |
| --- | --- | --- |
| `foldDiacritics` | `true` | Türkçe harfleri ASCII karşılıklarıyla eşler |
| `matchPrefixes` | `true` | önek eşleşmesi |
| `minPrefixLength` | `3` | daha kısa sözcük önek olarak eşleşmez |
| `matchSuffixes` | `true` | ek ve kesme işareti eşleşmesi |
| `minStemLength` | `3` | daha kısa kök ek almaz (kesmeden önce iki harf yeter) |
| `softening` | `true` | ünsüz yumuşaması |
| `minSofteningStemLength` | `4` | daha kısa kök yumuşamaz |

## Takma adlar (alias)

Eşanlamlıları siz verirsiniz; pakette sözlük yoktur.

```dart
final matcher = TurkishMatcher(aliases: {
  'tv': ['televizyon'],
  'cep tel': ['akıllı telefon'],
});
matcher.matches('tv', 'Televizyon sehpası');   // true
```

Anahtarlar tam sözcüklerle karşılaştırılır (`tvler`, `tv` anahtarını
tetiklemez), en uzun anahtar kazanır, tek yönlüdür ve zincirleme uygulanmaz.
Yazılan sözcük, takma ad daha iyi bir eşleşme türü vermedikçe önceliklidir;
eşit değerler arasında ilki kullanılır. Sözcük içermeyen anahtar veya değer
`ArgumentError` verir.

## Sıralama ve vurgulama

Öncelik sırası: eşleşme türü, takma ad kullanılmaması, sadeleştirme gerekmemesi,
ana metinde eşleşme, sözcüklerin ardışık ve sıralı olması, ilk eşleşmenin daha
başta olması, eşleşmeyen sözcük sayısının az olması. Eşit sonuçlar özgün
sırasını korur; sayısal puan yoktur.

`match.ranges`, **özgün** metindeki `(start, end)` konumlarıdır (UTF-16 birimi,
`end` hariç); `String.substring` ve Flutter `TextSpan` ile doğrudan kullanılır.
Harfi birleşik işaretinden ayırmaz. Flutter örneği:
[README.md](../README.md#ranking-and-highlighting).

## API

| Öğe | İşlevi |
| --- | --- |
| `foldTurkish`, `lowerTurkish` | metni normalleştirir |
| `TurkishMatchOptions` | eşleşme kuralları |
| `TurkishMatcher` | `match(sorgu, metin)`, `matches(sorgu, metin)`, takma adlar |
| `TurkishMatch`, `TurkishMatchKind`, `TurkishRange` | sonuç ve vurgu aralıkları |
| `TurkishIndex<T>` | koleksiyonda `search(sorgu, limit:)` |
| `TurkishHit<T>` | `item`, `text`, `match` |

`TurkishIndex` anlık bir kopyadır; veri değişince yenisini kurun. Sözcük
içermeyen sorgu boş sonuç verir.

## Desteklenmeyenler

Aşağıdakiler ek eşleşmesi sayılmaz. Bazıları varsayılan ayarlarda yine de
**önek** olarak eşleşir.

| Durum | Örnek | Varsayılan ayar |
| --- | --- | --- |
| ünlü düşmesi | `burun` → `burnu` | eşleşmez |
| ünsüz türemesi | `hak` → `hakkı` | önek |
| uyuma uymayan alıntılar | `saat` → `saati` | önek |
| bu türden yumuşayanlar | `kalp` → `kalbi` | eşleşmez |
| düzensiz kökler | `su` → `suyu` | eşleşmez |
| fiil çekimi | `gel` → `geliyor` | önek |
| yapım ekleri | `tuz` → `tuzlu` | önek |
| `-ki` eki | `kapıdaki` → `kapı` | eşleşmez |
| üç harften kısa kökler | `ev` → `evde` (`Ev'de` eşleşir) | eşleşmez |
| metinde `i` yazılmış `ı` eki | `kitap` → `Kitabi` | eşleşmez |

Yazım hatası toleransı, metin ortasından arama, durak sözcükler ve tam Unicode
normalleştirmesi de yoktur. Noktalama yok sayılır: `C++`, `c` olarak aranır;
`eposta`, `e-posta`yı bulmaz.

### Olası yanlış eşleşmeler

Sözlük olmadığı için paket iki sözcüğün ilgisiz olduğunu bilemez:

- `kar`, `kara`yı ve `karı`yı; `bal`, `balın`ı bulur.
- Sadeleştirmeyle `saç`, `sacı`yı; `su`, `Şu`yu bulur.
- `balina`, Türkçe harfsiz yazılmış `balına` da olabilir; bu yüzden gerçek
  `Balina` sonuçlarının ardından `Bal`ı da bulur. `cami` de aynı şekilde
  `Cam`ı bulur.

Bunlar bilerek bırakıldı: sözlük olmadan `kar` → `karı` veya `arabasi` →
`Araba` gibi istenen eşleşmelerden ayrılamaz. `minStemLength` değerini
yükseltmek, sadeleştirmeyi kapatmak veya `TurkishMatchOptions.exact()`
kullanmak, daha az sonuç pahasına kesinlik sağlar.

## Başarım

Üç sözcük ve bir sayıdan oluşan sentetik adlarda, `limit: 20` ile yedi sorgu.
Değerler ortancadır ([ölçüm betiği](../benchmark/search_benchmark.dart)).

| Öğe sayısı | Dizin kurma | Bir arama |
| --- | --- | --- |
| 100 | 0,4 – 1,1 ms | 0,01 – 0,1 ms |
| 1.000 | 4 – 4,2 ms | 0,08 – 0,7 ms |
| 10.000 | 65 – 76 ms | 2 – 10 ms |

Ortam: Dart 3.11.5 (windows_x64), Windows 11, AMD Ryzen AI 5 340, 31 GB RAM,
pil ile çalışan dizüstü. Aynı makinede oturumlar arasında birkaç milisaniyelik
oynama görüldü. Telefon ve tarayıcılarda sonuç farklı olacaktır. Her arama tüm
öğeleri tarar; ters dizin yoktur. Büyük koleksiyonlar için veritabanı veya arama
motoru kullanın.

## Katkı ve lisans

[CONTRIBUTING.md](../CONTRIBUTING.md). Lisans: MIT, [LICENSE](../LICENSE).
