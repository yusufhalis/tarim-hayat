-- ════════════════════════════════════════════════════════════════════════════
--  Tohum · 14 — Başlangıç dersleri (kısa okuma metinleri)
--
--  Genel bilgilendirme amaçlıdır; veteriner hekim / ziraat mühendisi kontrolünden
--  geçirilip Yönetim Paneli'nden düzenlenebilir. Seminer ve video bağlantısı YAZILMAZ.
-- ════════════════════════════════════════════════════════════════════════════
insert into public.courses (id, slug, title, category, level, summary, cover, sort_order, is_published) values
  ('14000000-0000-4000-8000-000000000001', 'buzagi-kayiplarini-azaltma', 'Buzağı Kayıplarını Azaltma', 'Hayvancılık', 'Başlangıç',
   'Doğumdan sütten kesime kadar buzağıyı hayatta tutan temel alışkanlıklar.', 'asset:vet/calf_care_01.jpg', 1, true),
  ('14000000-0000-4000-8000-000000000002', 'sut-sigirlarinda-besleme', 'Süt Sığırlarında Besleme', 'Besleme', 'Orta',
   'Laktasyon dönemine göre yemleme ve sindirim sorunlarını önleme.', 'asset:cattle/herd_barn_01.jpg', 2, true),
  ('14000000-0000-4000-8000-000000000003', 'kaliteli-misir-silaji-yapimi', 'Kaliteli Mısır Silajı Yapımı', 'Besleme', 'Başlangıç',
   'Hasattan açılışa kadar silaj kalitesini belirleyen dört adım.', 'asset:feed/silage_clamp_01.jpg', 3, true),
  ('14000000-0000-4000-8000-000000000004', 'damla-sulama-ile-verim', 'Damla Sulama ile Verim', 'Bitkisel Üretim', 'Orta',
   'Suyu ve gübreyi kök bölgesine boşa harcamadan ulaştırma.', 'asset:education/crop_rows_01.jpg', 4, true),
  ('14000000-0000-4000-8000-000000000005', 'dijital-ciftcilige-giris', 'Dijital Çiftçiliğe Giriş', 'Teknoloji', 'Başlangıç',
   'Defter yerine telefon: sürü kaydı, hatırlatma ve gelir-gider takibi.', 'asset:farm/drone_field_01.jpg', 5, true),
  ('14000000-0000-4000-8000-000000000006', 'koyunculukta-kuzulama-donemi', 'Koyunculukta Kuzulama Dönemi', 'Hayvancılık', 'Orta',
   'Kuzulama bölmesinden ilk 24 saate kadar yapılacaklar.', 'asset:sheep_goat/lamb_02.jpg', 6, true)
on conflict (id) do nothing;

insert into public.course_lessons (id, course_id, "position", title, minutes, body) values
  ('14010000-0000-4000-8000-000000000101', '14000000-0000-4000-8000-000000000001', 1, 'Doğum öncesi hazırlık', 2,
'Buzağı bakımı doğumdan önce, gebe ineğin bakımıyla başlar.

• İneği doğumdan yaklaşık 60 gün önce kuruya çıkar; bu süre memenin dinlenmesi ve kaliteli ağız sütü için gereklidir.
• Beklenen doğumdan 1-2 hafta önce hayvanı temiz, kuru ve geniş bir doğum bölmesine al.
• Buzağı ishaline karşı anneye yapılan gebelik aşılarını veteriner hekiminle planla. Bu aşılar buzağıya ağız sütüyle geçer.
• Doğum setini önceden hazırla: temiz havlu, eldiven, göbek için iyotlu solüsyon, biberon ve hekiminin telefon numarası.

Doğum başladığında hayvanı uzaktan izle. Uzun süren ve ilerlemeyen ıkınmada beklemeden hekimini ara.'),
  ('14010000-0000-4000-8000-000000000102', '14000000-0000-4000-8000-000000000001', 2, 'Ağız sütü ne zaman, ne kadar verilir?', 2,
'Buzağı bağışıklık maddeleri olmadan doğar; onları yalnızca ağız sütünden alır.

• İlk ağız sütünü doğumdan sonraki ilk 2 saat içinde ver.
• İlk 12 saatte toplam miktar, canlı ağırlığın yaklaşık %10''u olmalı. 40 kiloluk bir buzağı için bu 4 litre demektir.
• Bağırsağın bağışıklık maddelerini emme gücü saatler içinde azalır ve yaklaşık 24 saatte biter. Geç verilen süt aynı korumayı sağlamaz.
• Ağız sütü koyu, kremsi ve temiz olmalı; kanlı ya da sulu sütü verme.

Fazla kaliteli ağız sütünü temiz kapta dondurup saklayabilirsin. Kaynar suda değil, 45-50 derece suda yavaşça çöz.'),
  ('14010000-0000-4000-8000-000000000103', '14000000-0000-4000-8000-000000000001', 3, 'İshal ve zatürrede erken belirtiler', 2,
'İlk haftalardaki kayıpların çoğu ishal ve solunum hastalıklarından kaynaklanır. Erken fark etmek hayat kurtarır.

İshalde: sulu dışkı, emme isteğinin azalması, çökük gözler, soğuk kulaklar ve ayağa kalkmakta zorlanma.
Zatürrede: öksürük, hızlı nefes, burun akıntısı ve 39,5 derecenin üzerinde ateş.

• İshalli buzağıyı en çok susuzluk öldürür. Hekiminin önerdiği elektrolitli sıvıyı hemen vermeye başla.
• Hasta buzağıyı ayır; onu sağlıklılardan sonra besle ve ekipmanı yıka.
• Antibiyotiği kendi kararınla kullanma. Yanlış ilaç hem hayvana hem cebine zarar verir.

Buzağı ayağa kalkmıyor ya da emmiyorsa bekleme, hekimini ara.'),
  ('14010000-0000-4000-8000-000000000104', '14000000-0000-4000-8000-000000000001', 4, 'Buzağı kulübesi ve altlık düzeni', 2,
'Kuru, temiz ve cereyansız bir yer, ilaçtan ucuz korumadır.

• Buzağıyı ilk haftalarda tek kişilik kulübede tut; hastalığın bulaşmasını azaltır.
• Kulübeyi hâkim rüzgâra sırtını dönecek ve güneş alacak şekilde yerleştir.
• Bol ve kuru sap kullan. Diz testi yap: altlığa 20 saniye diz çök, dizin ıslanıyorsa altlığı yenile.
• Amonyak kokusu alıyorsan havalandırma yetersizdir.
• Buzağı çıktıktan sonra kulübeyi yıka, dezenfekte et ve kurumaya bırak. Mümkünse yerini değiştir.

Temiz suyu ilk günlerden, buzağı başlangıç yemini ilk haftadan itibaren önünde bulundur.'),

  ('14010000-0000-4000-8000-000000000201', '14000000-0000-4000-8000-000000000002', 1, 'Laktasyon dönemine göre rasyon', 2,
'İneğin ihtiyacı yıl boyunca aynı değildir. Rasyonu döneme göre ayarlamak hem verimi hem döl tutmayı etkiler.

• Erken dönem (doğumdan sonraki ilk 100 gün): süt hızla yükselir ama iştah geriden gelir. En kaliteli kaba yemi bu gruba ver, kesif yemi yavaş yavaş artır.
• Orta dönem: verim ve yem tüketimi dengededir. Amaç verimi korumak ve kondisyonu toparlamaktır.
• Son dönem: verim düşer. Fazla kesif yem yağlanmaya yol açar; yağlı inek doğumda daha çok sorun yaşar.

Hayvanları mümkünse verime göre gruplandır. Sürü Yönetimi''ndeki süt kayıtların bu ayrımı kolaylaştırır.'),
  ('14010000-0000-4000-8000-000000000202', '14000000-0000-4000-8000-000000000002', 2, 'Kaba ve kesif yem dengesi', 2,
'İşkembe sağlığı kaba yemle korunur. Verimi artırmak için yalnızca kesif yemi yükseltmek çoğu zaman ters teper.

• Rasyondaki kuru maddenin en az %40-50''si kaliteli kaba yemden gelmeli.
• Kesif yemi tek öğünde yığma; öğün başına 3-3,5 kiloyu geçmeden gün içine yay.
• Kaba yemi çok ince doğrama; ineğin geviş getirmesi gerekir. Dinlenen ineklerin en az yarısı geviş getiriyor olmalı.

Şu belirtiler asidoz işareti olabilir: sulu ve köpüklü dışkı, süt yağında düşme, iştah dalgalanması, topallık. Bu durumda kesif yemi azalt ve hekimine danış.'),
  ('14010000-0000-4000-8000-000000000203', '14000000-0000-4000-8000-000000000002', 3, 'Kuru dönem beslemesi', 2,
'Kuru dönem tatil değil, bir sonraki laktasyonun hazırlığıdır.

• Yaklaşık 60 gün sürer. İlk bölümde enerjisi düşük, lifi yüksek kaba yem ağırlıklı besle.
• Son 3 haftada, doğumdan sonra verilecek yeme azar azar alıştır.
• Kuru ineğe yüksek kalsiyumlu yem (bol yonca gibi) vermek doğumdan sonra süt hummasını artırabilir. Kuru dönem için hazırlanmış mineral kullan.
• Kondisyon puanı 5 üzerinden 3-3,5 olmalı. Bu dönemde zayıflatma da, yağlandırma da yapma.

Doğumdan sonra yerden kalkamayan, kulakları soğuk ve uyuşuk bir inek acil durumdur; hemen hekim çağır.'),
  ('14010000-0000-4000-8000-000000000204', '14000000-0000-4000-8000-000000000002', 4, 'Yem değişiminde geçiş süreci', 2,
'İşkembedeki mikroplar yeni yeme bir günde alışamaz. Ani değişim iştahsızlık, ishal ve verim kaybı yapar.

Yeni yeme 2-3 haftada geç:
• İlk günler: %75 eski, %25 yeni yem
• Sonra: yarı yarıya
• Ardından: %25 eski, %75 yeni yem
• Son olarak: tamamen yeni yem

Silo değiştirirken, meraya çıkarken ve kesif yem markasını değiştirirken de aynı kural geçerlidir. Geçiş boyunca dışkıyı, geviş getirmeyi ve günlük sütü izle; sorun görürsen bir önceki adıma dön.'),

  ('14010000-0000-4000-8000-000000000301', '14000000-0000-4000-8000-000000000003', 1, 'Doğru hasat zamanı', 2,
'Silajın kalitesi tarlada belirlenir. En sık yapılan hata erken ya da geç biçmektir.

• Hedef, bitkinin tamamında %30-35 kuru maddedir.
• Pratik ölçü süt çizgisidir: koçanı ortadan kır, tanedeki sert ve yumuşak kısım arasındaki çizgiye bak. Çizgi tanenin yarısı ile üçte ikisi arasına indiyse zamanı gelmiştir.
• Erken biçimde silajdan su akar, besin kaybolur ve ekşime fazla olur.
• Geç biçimde bitki kurur, iyi sıkışmaz ve küflenir.

Biçim yüksekliğini 20-25 santimetreden aşağı indirme; toprak karışması silajı bozar.'),
  ('14010000-0000-4000-8000-000000000302', '14000000-0000-4000-8000-000000000003', 2, 'Parça boyu ve sıkıştırma', 2,
'Silajı bozan şey havadır. Doğru parça boyu ve iyi sıkıştırma havayı dışarıda bırakır.

• Parça boyu 1-2 santimetre olmalı; taneler kırılmış olmalı.
• Mısırı siloya 15-20 santimetrelik ince tabakalar hâlinde yay.
• Her tabakayı ağır bir traktörle, yavaş ve üst üste binen geçişlerle çiğne. Kenarlara ayrıca dikkat et.
• Ayağınla bastığında çökmüyorsa yeterince sıkışmıştır.

Malzeme çiğneme hızından daha hızlı geliyorsa taşımayı yavaşlat. Traktörü devrilme riskine karşı kenara çok yaklaştırma.'),
  ('14010000-0000-4000-8000-000000000303', '14000000-0000-4000-8000-000000000003', 3, 'Örtme ve hava almayı önleme', 2,
'Silo dolar dolmaz kapatılmalıdır. Açık kalan her gün üst tabakadan yem kaybettirir.

• Dolumu 1-3 günde bitir ve aynı gün ört.
• Sağlam silaj örtüsü kullan; üzerine boşluk kalmayacak şekilde lastik ya da kum torbası diz.
• Kenarları toprakla ya da torbayla sıkıca kapat; yağmur suyunun girmesini önle.
• Örtüyü haftalık kontrol et, delikleri hemen bantla. Kuş ve kemirgenlere karşı önlem al.

Mayalanmanın oturması için siloyu en az 6-8 hafta açma.'),
  ('14010000-0000-4000-8000-000000000304', '14000000-0000-4000-8000-000000000003', 4, 'Silaj kalitesini gözle değerlendirme', 2,
'Laboratuvar tahlili en doğrusudur, ama göz ve burun da çok şey söyler.

• İyi silaj: sarımsı yeşil renk, hafif ekşi ve hoş koku, yapısı bozulmamış parçalar.
• Kahverengi ve yanık şeker kokulu: kızışmış, besin değeri düşmüştür.
• Kötü, tereyağı benzeri ağır koku: yanlış mayalanma olmuştur.
• Beyaz, yeşil ya da siyah küf: o kısmı at, hayvana verme. Gebe hayvanlarda risk daha büyüktür.

Siloyu açtıktan sonra yüzeyden her gün en az 15-20 santimetre al; sıcak havada daha fazla. Yüzeyi düz tut ve kestiğini aynı gün yedir.'),

  ('14010000-0000-4000-8000-000000000401', '14000000-0000-4000-8000-000000000004', 1, 'Sistem parçaları ve kurulum', 2,
'Damla sulamada zincirin en zayıf halkası verimi belirler. Parçaları tanımak arızayı bulmayı kolaylaştırır.

• Su kaynağı ve pompa: sistemi istenen basınçta besler.
• Filtreler: kuyu suyunda kum ayırıcı, gölet ve kanal suyunda kum-çakıl filtresi; ardından elek ya da disk filtre.
• Gübre tankı ve geri akış önleyici.
• Ana boru, yan borular ve damla boruları.
• Manometreler ve vanalar.

Kurulumdan önce toprak ve su tahlili yaptır. Boru çapını ve damlatıcı aralığını ürüne, toprağa ve sıra uzunluğuna göre bir uzmana projelendir.'),
  ('14010000-0000-4000-8000-000000000402', '14000000-0000-4000-8000-000000000004', 2, 'Sulama zamanını planlama', 2,
'Damla sulamanın kazancı, suyu doğru zamanda ve gerektiği kadar vermekten gelir.

• Takvime göre değil, bitkinin ve toprağın durumuna göre sula.
• Kök derinliğinden toprak al ve avcunda sık: dağılıyorsa kuru, topak olup parmağını hafif nemlendiriyorsa uygundur. Tansiyometre daha kesin sonuç verir.
• Kumlu toprakta az ama sık, killi toprakta daha seyrek ve uzun sula.
• Buharlaşmayı azaltmak için sabah erken, akşam ya da gece sula.
• Çiçeklenme ve meyve tutumu gibi hassas dönemlerde susuz bırakma.

Her sulamanın süresini not al; sonraki yılın planı bu kayıtlardan çıkar.'),
  ('14010000-0000-4000-8000-000000000403', '14000000-0000-4000-8000-000000000004', 3, 'Damlatıcı bakımı ve filtre temizliği', 2,
'Tıkanan damlatıcı fark edilmeden bitkiyi susuz bırakır.

• Filtrenin girişindeki ve çıkışındaki basıncı karşılaştır. Fark normalin üzerine çıktıysa filtreyi temizle.
• Damla borularının uçlarını birkaç haftada bir aç ve su berraklaşana kadar yıka.
• Tarlanın başında ve sonunda birkaç damlatıcının altına kap koyup akan suyu karşılaştır; büyük fark tıkanma ya da basınç sorunudur.
• Kireçli suda asitle temizlik gerekebilir. Asidi mutlaka uzman önerisiyle, eldiven ve gözlükle kullan; asidi suya ekle, suyu aside değil.

Sezon sonunda sistemi temiz suyla yıka, boşalt ve boruları güneşten koru.'),
  ('14010000-0000-4000-8000-000000000404', '14000000-0000-4000-8000-000000000004', 4, 'Gübreyi suyla verme', 2,
'Gübreyi sulama suyuyla vermek hem gübreyi hem işçiliği azaltır.

• Suda tamamen eriyen gübre kullan; tortu damlatıcıyı tıkar.
• Kalsiyumlu gübreyi sülfatlı ve fosforlu gübrelerle aynı tankta karıştırma; çöker.
• Sıra şöyle olmalı: önce temiz su, sonra gübreli su, en son 15-20 dakika yine temiz su.
• Miktarı toprak tahliline göre belirle ve küçük dozlara böl.
• Geri akış önleyici olmadan gübreleme yapma; gübreli su kuyuna karışabilir.

Yaprakların kenarında yanma görürsen dozu düşür ve bir ziraat mühendisine danış.'),

  ('14010000-0000-4000-8000-000000000501', '14000000-0000-4000-8000-000000000005', 1, 'Küpe numarasıyla sürü kaydı', 2,
'Dijital takibin temeli, her hayvanın tek bir kaydının olmasıdır.

• Sürü Yönetimi sayfasında "Hayvan Ekle" düğmesine bas.
• Küpe numarasını TR ile birlikte yaz; aynı numara ikinci kez kaydedilmez.
• Irk, cinsiyet, doğum tarihi ve grubu doldur. Anne ve babayı seçersen soy ağacı kendiliğinden oluşur.
• Son aşıyı da eklersen takvimin eksiksiz başlar.

Kayıtlarını yalnızca sen görürsün. İstediğin zaman PDF ya da Excel olarak indirebilirsin.'),
  ('14010000-0000-4000-8000-000000000502', '14000000-0000-4000-8000-000000000005', 2, 'Aşı ve doğum hatırlatmaları', 2,
'Unutulan bir aşı bütün sürüyü riske atabilir. Takvimi telefonun hatırlasın.

• Takvim sekmesinden aşıyı, tarihini ve hangi gruba yapılacağını ekle.
• Düzenli aşılarda tekrar süresini yaz; aşıyı tamamladığında bir sonraki kendiliğinden açılır.
• Hatırlatma iki gün önce ve aynı gün gelir.
• Gebe hayvana beklenen doğum tarihini girersen bir hafta kala uyarı alırsın.

Aşı programını bölgendeki hastalık durumuna göre veteriner hekiminle birlikte hazırla.'),
  ('14010000-0000-4000-8000-000000000503', '14000000-0000-4000-8000-000000000005', 3, 'Gelir-gider takibi', 2,
'Kâr ettiğini hissetmek yetmez, görmek gerekir.

• Her yem, işçilik, veteriner ve enerji giderini gün geçmeden kaydet.
• Süt ve hayvan satışlarını gelir olarak ekle. Hayvanı sürüden "satıldı" olarak çıkarırsan gelir kendiliğinden yazılır.
• Aylık grafikte giderin en büyük kalemine bak; çoğu işletmede bu yemdir.
• Litre maliyetini bul: aylık toplam gideri, o ay üretilen süte böl. Satış fiyatınla karşılaştır.

Üç ayın kaydı, hangi masrafın kısılabileceğini açıkça gösterir.'),
  ('14010000-0000-4000-8000-000000000504', '14000000-0000-4000-8000-000000000005', 4, 'Drone ile arazi gözlemi', 2,
'Drone, tarlanın tamamını dakikalar içinde yukarıdan görmeni sağlar.

• Renk farklarına bak: sararan ya da seyrek alanlar su, gübre veya hastalık sorununa işaret edebilir.
• Aynı yüksekliği ve rotayı kullanarak 1-2 haftada bir uç; değişimi karşılaştır.
• Gördüğün sorunlu noktaya mutlaka yürüyerek git ve yerinde incele.
• Merada hayvan ararken alçaktan uçma; sürüyü ürkütür.

Uçmadan önce Sivil Havacılık Genel Müdürlüğü''nün kayıt ve uçuş izni kurallarını kontrol et. İnsanların ve havaalanlarının yakınında uçma.'),

  ('14010000-0000-4000-8000-000000000601', '14000000-0000-4000-8000-000000000006', 1, 'Kuzulama bölmesi hazırlığı', 2,
'Kuzu kayıplarının büyük bölümü ilk günlerde olur. Hazırlık doğumdan önce biter.

• Ağılın kuru ve cereyansız bir köşesine yaklaşık 1,2 x 1,2 metrelik bölmeler kur. Her 8-10 koyun için bir bölme yeterlidir.
• Her doğumdan sonra altlığı değiştir ve zemini kireçle ya da dezenfektanla temizle.
• Hazır bulundur: temiz havlu, eldiven, göbek için iyot, biberon ve derece.
• Isıtma lambası kullanacaksan sağlam as; saman kolay tutuşur.

Anne ile kuzuyu 1-3 gün birlikte bölmede tut; birbirlerini tanımaları bu sürede olur.'),
  ('14010000-0000-4000-8000-000000000602', '14000000-0000-4000-8000-000000000006', 2, 'Doğuma ne zaman müdahale edilir?', 2,
'Koyunların çoğu yardımsız doğurur. Erken ve gereksiz müdahale zarar verir.

Şu durumlarda hekimini ara:
• Güçlü ıkınma 45-60 dakikadır sürüyor ve ilerleme yoksa,
• Su kesesi patladıktan sonra bir saat içinde kuzu gelmediyse,
• Yalnızca baş, tek ayak ya da kuyruk görünüyorsa,
• Koyun bitkin düştüyse ya da kötü kokulu akıntı varsa.

Müdahale edeceksen tırnaklarını kes, ellerini yıka, eldiven ve kayganlaştırıcı kullan. Asla zorla çekme.

Önemli: gebe kadınlar kuzulama işinde çalışmamalıdır; koyundan insana geçen bazı hastalıklar bebeğe zarar verebilir.'),
  ('14010000-0000-4000-8000-000000000603', '14000000-0000-4000-8000-000000000006', 3, 'İlk 24 saatte kuzu bakımı', 2,
'Kuzu için ilk gün en kritik gündür.

• Ağzını ve burnunu temizle, annesinin yalamasına izin ver; gerekirse havluyla kurula.
• İlk 2 saat içinde ağız sütü emdiğinden emin ol. İlk gün toplam ihtiyaç kilogram başına yaklaşık 200 mililitredir.
• Göbek kordonunu iyotlu solüsyona batır.
• Ağzının içi soğuksa ve kuzu halsizse üşümüştür. Önce kurula ve ısıt, sonra besle.
• İkizlerde zayıf olanın emip emmediğini ayrıca kontrol et.

Annesi kabul etmeyen kuzuyu biberonla ya da başka bir anneye alıştırarak besle.'),
  ('14010000-0000-4000-8000-000000000604', '14000000-0000-4000-8000-000000000006', 4, 'Anne koyunun beslenmesi', 2,
'Kuzunun gelişiminin büyük bölümü gebeliğin son 6 haftasında olur; koyunun ihtiyacı da bu dönemde artar.

• Son 6 haftada kaliteli kuru ot ve kademeli artan kesif yem ver.
• Karındaki kuzular büyüdükçe koyun bir seferde az yer; yemi günde iki ya da üç öğüne böl.
• İkiz bekleyen ve zayıf koyunları ayrı besle. Sürüden ayrılan, durgun, yemeyen gebe koyunda gebelik zehirlenmesinden şüphelen ve hekimini ara.
• Kuzulamadan sonra süt için suyu hiç eksik etme; emziren koyun çok su içer.

Yem değişimini doğuma denk getirme; geçişi önceden tamamla.')
on conflict (id) do nothing;
