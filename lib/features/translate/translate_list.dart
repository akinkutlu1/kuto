import 'package:flutter/material.dart';
import 'translate_learn.dart';
import 'sentence_texts.dart';

class _UnitItem {
  final String title;
  final String subtitle;
  /// Cümle verisindeki konu anahtarı (_getIndexForUnit ile eşleşir).
  final int unitNumber;
  /// Listede gösterilen sıra numarası.
  final int displayNumber;

  _UnitItem(this.title, this.subtitle, this.unitNumber, [this.displayNumber = 0]);

  _UnitItem numbered(int n) => _UnitItem(title, subtitle, unitNumber, n);
}

class _Section {
  final String name;
  final List<_UnitItem> units;
  const _Section(this.name, this.units);
}

class TranslateListPage extends StatefulWidget {
  const TranslateListPage({super.key});

  @override
  State<TranslateListPage> createState() => _TranslateListPageState();
}

class _TranslateListPageState extends State<TranslateListPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Konu Listesi'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Column(
        children: [
          // Arama kutusu
          Padding(
        padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              style: TextStyle(
                color: Theme.of(context).textTheme.bodyLarge?.color,
              ),
              decoration: InputDecoration(
                hintText: 'Konu ara...',
                hintStyle: TextStyle(
                  color: Theme.of(context).textTheme.bodyLarge?.color?.withOpacity(0.6),
                ),
                prefixIcon: Icon(
                  Icons.search,
                  color: Theme.of(context).textTheme.bodyLarge?.color?.withOpacity(0.7),
                ),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.clear,
                          color: Theme.of(context).textTheme.bodyLarge?.color?.withOpacity(0.7),
                        ),
                        onPressed: () {
                          setState(() {
                            _searchController.clear();
                            _searchQuery = '';
                          });
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: Theme.of(context).colorScheme.outline.withOpacity(0.3),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: Theme.of(context).colorScheme.outline.withOpacity(0.3),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: Theme.of(context).colorScheme.primary,
                    width: 2,
                  ),
                ),
                filled: true,
                fillColor: Theme.of(context).cardColor,
              ),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value.toLowerCase();
                });
              },
            ),
          ),
          // Konu listesi
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
                children: _buildFilteredUnits(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Colors.blue,
        ),
      ),
    );
  }

  Widget _buildUnitWidget(_UnitItem unit) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      elevation: Theme.of(context).brightness == Brightness.dark ? 4 : 2,
      color: Theme.of(context).cardColor,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).colorScheme.primary,
          child: Text(
            unit.displayNumber.toString(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        title: Text(
          unit.title,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 16,
            color: Theme.of(context).textTheme.bodyLarge?.color,
          ),
        ),
        subtitle: unit.subtitle.isNotEmpty 
            ? Text(
                unit.subtitle,
                style: TextStyle(
                  color: Theme.of(context).textTheme.bodyMedium?.color,
                ),
              ) 
            : null,
        trailing: Icon(
          Icons.arrow_forward_ios, 
          size: 16,
          color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.7),
        ),
        onTap: () {
          // Navigate to translate.learn.dart with specific index
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => TranslateLearnPage(
                initialIndex: _getIndexForUnit(unit.unitNumber),
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _buildFilteredUnits() {
    final allUnits = _getAllUnits();
    
    if (_searchQuery.isEmpty) {
      return allUnits.map<Widget>((unit) {
        if (unit is _UnitItem) {
          return _buildUnitWidget(unit);
        }
        return unit as Widget; // Section titles
      }).toList();
    }
    
    final filteredUnits = allUnits.where((unit) {
      if (unit is _UnitItem) {
        return unit.title.toLowerCase().contains(_searchQuery) ||
               unit.subtitle.toLowerCase().contains(_searchQuery);
      }
      return true; // Section titles are always shown
    }).toList();
    
    if (filteredUnits.isEmpty) {
      return [
        Center(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Text(
              'Aradığınız konu bulunamadı',
              style: TextStyle(
                fontSize: 16, 
                color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.6),
              ),
            ),
          ),
        ),
      ];
    }
    
    return filteredUnits.map<Widget>((unit) {
      if (unit is _UnitItem) {
        return _buildUnitWidget(unit);
      }
      return unit as Widget; // Section titles
    }).toList();
  }

  List<dynamic> _getAllUnits() {
    final sections = <_Section>[
      _Section('BAŞLANGIÇ', [
        _UnitItem('Ben, sen, o: Özne zamirleri', 'I, you, he, she, it, we, they', 1),
        _UnitItem('Bu mu, şu mu?', 'this, that, these, those', 9),
        _UnitItem('Tanımlıklar', 'a / an / the ne zaman kullanılır?', 4),
        _UnitItem('Kimin? İyelik sıfatları', 'my, your, his, her, our, their', 2),
        _UnitItem('Nerelisin?', 'Where are you from? ile ülke sormak', 6),
        _UnitItem('Milliyetler', 'Turkish, German, Japanese…', 10),
        _UnitItem('Kaç yaşındasın?', 'How old…? ile yaş konuşmak', 5),
        _UnitItem('Ne iş yapıyorsun?', 'Meslekler ve What do you do?', 8),
        _UnitItem('Soru kelimeleri', 'what, where, who, why, how…', 3),
        _UnitItem('Renkler', 'What colour is it?', 7),
        _UnitItem('Nesneleri tarif etmek', 'big, small, old, new, hot, cold…', 14),
        _UnitItem('Saat kaç?', 'Saati sormak ve söylemek', 13),
        _UnitItem('To be: şimdi ve geçmişte', 'am, is, are, was, were', 27),
        _UnitItem('Bir yerde bir şey var', 'there is / there are', 16),
        _UnitItem('Nerede duruyor?', 'in, on, under, next to, behind…', 11),
        _UnitItem('Sahip olduklarımız', 'have got / has got', 15),
        _UnitItem('Ali\'nin kitabı', '\'s ve of ile sahiplik', 12),
        _UnitItem('Yapabildiklerimiz', 'can / can\'t', 18),
        _UnitItem('Sayılamayan isimler', 'some, any, no ile miktar', 17),
        _UnitItem('Komut ve talimat vermek', 'Sit down! Don\'t run!', 21),
      ]),
      _Section('GELİŞEN', [
        _UnitItem('Bana, sana, ona', 'me, you, him, her, us, them', 20),
        _UnitItem('Benimki, seninki', 'mine, yours, his, hers, ours, theirs', 19),
        _UnitItem('Her gün yaptıklarımız', 'Present Simple: rutinler ve genel gerçekler', 24),
        _UnitItem('Şu anda olanlar', 'Present Continuous: -yor hâli', 23),
        _UnitItem('Sürekli hâle girmeyen fiiller', 'know, like, want, believe…', 25),
        _UnitItem('Gün, tarih ve saat bildirmek', 'in, on, at', 22),
        _UnitItem('Ne kadar, kaç tane?', 'much, many, a few, a little, a lot of', 31),
        _UnitItem('Sık kullanılan edatlar', 'to, for, with, by, of, about', 26),
        _UnitItem('Dün olanlar', 'Past Simple: düzenli ve düzensiz fiiller', 28),
        _UnitItem('Planlar ve niyetler', 'be going to', 30),
        _UnitItem('Anlık kararlar ve tahminler', 'will', 29),
        _UnitItem('Hadi şunu yapalım', 'Let\'s, Shall we, How about, Why don\'t we', 32),
        _UnitItem('Yapabilmek', 'can, could, be able to', 37),
        _UnitItem('Belki, rica ve izin', 'may, might, can, could', 34),
        _UnitItem('Nazikçe istemek', 'Would you…? / Do you mind…?', 36),
        _UnitItem('Zorunluluk ve tavsiye', 'must, have to, need to, should', 33),
        _UnitItem('Beklentiler ve uyarılar', 'had better, be supposed to', 35),
        _UnitItem('Nasıl yapıldığını anlatmak', 'quickly, carefully, well…', 53),
        _UnitItem('Kendim, kendin', 'myself, yourself, themselves…', 56),
      ]),
      _Section('AKICI', [
        _UnitItem('Daha … : Karşılaştırma', 'taller, more expensive, less…', 41),
        _UnitItem('En …', 'the tallest, the most, the least', 42),
        _UnitItem('Eşitlik kurmak', 'as … as / not as … as', 43),
        _UnitItem('Benzer mi, farklı mı?', 'like, alike, the same as, similar to, different from', 44),
        _UnitItem('O sırada ne yapıyordun?', 'Past Continuous', 38),
        _UnitItem('Zaman bağlaçları', 'when, while, before, after, until, as soon as', 39),
        _UnitItem('Kim aradı? Kimi aradın?', 'Özne ve nesne soruları', 40),
        _UnitItem('Yaşanmışlıklar ve yeni bitenler', 'Present Perfect', 45),
        _UnitItem('Ne zamandır devam ediyor?', 'Present Perfect Continuous', 46),
        _UnitItem('Ondan önce olmuştu', 'Past Perfect', 47),
        _UnitItem('Bir süredir yapıyordu', 'Past Perfect Continuous', 48),
        _UnitItem('Yarın bu saatte', 'Future Continuous', 49),
        _UnitItem('O zamana kadar bitmiş olacak', 'Future Perfect', 50),
        _UnitItem('O zamana kadar şu kadar süredir', 'Future Perfect Continuous', 51),
        _UnitItem('Geçmişten bakınca gelecek', 'was going to, would', 52),
        _UnitItem('Biri, bir şey, hiçbir yer', 'someone, anything, nowhere…', 54),
        _UnitItem('Bu olan, kırmızı olanlar', 'one / ones ile tekrardan kaçınmak', 55),
        _UnitItem('Sıkılmış mı, sıkıcı mı?', '-ed ve -ing ile biten sıfatlar', 58),
        _UnitItem('Fazla mı, yeterli mi?', 'too ve enough', 60),
        _UnitItem('The ne zaman gerekir?', 'the kullanımında ince noktalar', 57),
      ]),
      _Section('USTA', [
        _UnitItem('Fiilden sonra -ing mi, to mu?', 'Gerund ve infinitive', 62),
        _UnitItem('… değil mi?', 'Question tags', 61),
        _UnitItem('Ben de / Ben de değil', 'so, too, either, neither, as well', 64),
        _UnitItem('Tercihlerimiz', 'prefer, would rather', 63),
        _UnitItem('Alışkanlıklar: eski ve yeni', 'used to, would, be used to, get used to', 65),
        _UnitItem('Sık karıştırılan kelimeler', 'Benzer görünen, farklı anlamlı ikililer', 59),
        _UnitItem('Yapılan iş önemli olduğunda', 'Edilgen yapı (passive voice)', 69),
        _UnitItem('Birine bir şey yaptırmak', 'make, let, have, get', 71),
        _UnitItem('Cümleleri bağlayan zamirler', 'who, which, that, where, whose…', 70),
        _UnitItem('Eğer … ise', 'Koşul cümleleri ve unless', 66),
        _UnitItem('Keşke', 'wish ile dilekler ve pişmanlıklar', 67),
        _UnitItem('Geçmişe dair çıkarımlar', 'should / could / must have + V3', 68),
        _UnitItem('Başkasının sözlerini aktarmak', 'Reported speech', 74),
        _UnitItem('Cümle içinde cümle', 'Noun clauses: what he said, that it\'s true…', 83),
        _UnitItem('Buna rağmen', 'although, however, despite…', 76),
        _UnitItem('Sebep ve sonuç', 'because, so, due to, therefore…', 79),
        _UnitItem('Amaç bildirmek', 'so that, in order to', 81),
        _UnitItem('Olur da …', 'in case, in the event of', 80),
        _UnitItem('Öyle olsa bile', 'even if, whether', 82),
        _UnitItem('O kadar … ki', 'so … that, such … that', 72),
        _UnitItem('İkisi de / İkisinden biri', 'both … and, either … or', 77),
        _UnitItem('Sadece o değil', 'not only … but also, neither … nor', 78),
        _UnitItem('Hepsi, bazısı, hiçbiri', 'all of, most of, some of, none of', 73),
        _UnitItem('Diğeri, başkası, birbiri', 'other, another, the others, each other', 75),
        _UnitItem('Ne yapacağını bilmek / Her nerede', 'what to, how to, wherever, whenever', 84),
        _UnitItem('Kalıplaşmış edatlar', 'interested in, depend on, afraid of…', 85),
      ]),
    ];

    final result = <dynamic>[];
    var n = 1;
    for (final section in sections) {
      final first = n;
      final last = n + section.units.length - 1;
      result.add(_buildSectionTitle('${section.name} ($first-$last)'));
      for (final unit in section.units) {
        result.add(unit.numbered(n++));
      }
    }
    result.add(const SizedBox(height: 20));
    return result;
  }

  int _getIndexForUnit(int unitNumber) =>
      topicStartSentences[unitNumber - 1];

}
