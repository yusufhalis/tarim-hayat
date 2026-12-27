import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/icons.dart';
import '../widgets/ui.dart';

// SİTE SAHİBİ DOLDURACAK: veri sorumlusunun tam adı ya da ticaret unvanı ve açık
// adresi. İkisi de yazılınca sayfanın üstündeki uyarı kendiliğinden kalkar.
const _controller = '[Veri sorumlusunun adı ya da unvanı]';
const _address = '[Veri sorumlusunun açık adresi]';

/// KVKK aydınlatma metni. Veritabanında gerçekten saklananı anlatır: tablo, saklama
/// süresi ya da hesap kapatma kuralı değişirse bu metin de değişmelidir.
class PrivacyPage extends ConsumerWidget {
  const PrivacyPage({super.key});

  /// (başlık, [(madde başı, metin)]); madde başı boşsa düz paragraftır.
  List<(String, List<(String, String)>)> _sections(AppConfig config) => [
        ('Veri sorumlusu', [
          ('', 'Kişisel verilerin, 6698 sayılı Kişisel Verilerin Korunması Kanunu (KVKK) uyarınca veri sorumlusu olan $_controller tarafından bu metinde anlatıldığı gibi işlenir. Adres: $_address.'),
        ]),
        ('Hangi verilerini işliyoruz?', [
          ('Hesabın', 'Ad soyad, görünen ad, e-posta, telefon, rol, il ve ilçe, hakkında yazın, profil fotoğrafın, üyelik tarihin, son görülme zamanın, bildirim tercihlerin ve verdiğin onayların tarihi. Şifren yalnızca geri çevrilemeyen bir özet olarak saklanır.'),
          ('İlanların', 'Başlık, açıklama, fiyat, konum, adres notu, fotoğraflar ve görüntülenme sayıları.'),
          ('Yazışmaların', 'Mesajların, gönderdiğin dosyalar, teklif ve taleplerin, okunma bilgisi.'),
          ('Belgelerin', 'Doğrulama için yüklediğin kimlik, ÇKS, diploma, şirket ya da araç belgesi ile bir uyuşmazlıkta sunduğun belgeler. Din ve kan grubu gibi bilgileri istemiyoruz; eski nüfus cüzdanlarında bu alanları yüklemeden önce kapat.'),
          ('Sürü kayıtların', 'Hayvanların ve küpe numaraları, aşı ve muayene kayıtları, süt verimi, gelir-gider, fotoğraf ve belgeler.'),
          ('Hizmetler', 'Kiralama günleri, randevular, çalışma saatleri ve acil veteriner çağrısındaki açıklama, telefon ve tam konum.'),
          ('Kurumsal hesap', 'Kurum bilgileri, ekip üyeleri ve yetkileri, davet edilen kişinin adı ve e-postası, yüklenen tablo dosyasının adı ve sonucu.'),
          ('Destek ve güven', 'Destek taleplerin (üye değilsen yazdığın ad ve iletişim bilgisi), değerlendirmelerin, şikâyetlerin, uyuşmazlık ve emanet kayıtları.'),
          ('Kullanımın', 'Favorilerin, kayıtlı aramaların, baktığın ilanlar, hesaplamaların, eğitim ve webinar kayıtların, sorduğun sorular. Bir üyenin telefonunu görüntülediğinde bunun zamanı da kaydedilir.'),
          ('Bağlantı bilgisi', 'IP adresini kendi kayıtlarımıza yazmayız. Kötüye kullanımı önlemek ve görüntülenmeleri saymak için IP ve tarayıcı bilgisinden her gün değişen, geri çevrilemeyen bir özet üretiriz. Üyelik altyapımız ise oturum ve güvenlik kayıtlarında IP adresini ve tarayıcı bilgisini tutar.'),
          ('', 'Bu verileri, siteyi kullanırken doldurduğun formlardan, yüklediğin dosyalardan ve kullanım sırasında kendiliğinden oluşan kayıtlardan elektronik ortamda toplarız.'),
        ]),
        ('Neden işliyoruz?', [
          ('Hizmeti sunmak', 'Üyelik, ilan, mesaj, teklif, randevu, sürü takibi, kurumsal hesap ve destek. Hukuki sebep: üyelik sözleşmesinin kurulması ve ifası (KVKK m. 5/2-c).'),
          ('Güvenlik', 'Sahte ilanı ve dolandırıcılığı önlemek, belgeleri doğrulamak, istek ve dosya yükleme sınırı koymak, telefon görüntülemelerini izlemek. Hukuki sebep: meşru menfaat (m. 5/2-f).'),
          ('Hak ve yükümlülükler', 'Uyuşmazlıkları çözmek ve yetkili kurumların hukuka uygun taleplerini karşılamak. Hukuki sebep: hukuki yükümlülük (m. 5/2-ç) ve bir hakkın kurulması, kullanılması ya da korunması (m. 5/2-e).'),
          ('Tanıtım', 'E-posta ve SMS ile kampanya haberi göndermek. Yalnızca açık rızanla (m. 5/1); iznini Profil > Ayarlar bölümünden istediğin an geri alırsın.'),
          ('', 'İlanlar yayına girmeden önce otomatik bir risk puanıyla ön incelemeden geçer; riskli görünenlere ekibimiz bakar. Sonuca Yardım Merkezi’nden itiraz edebilirsin.'),
        ]),
        ('Kimler görür, kimlere aktarılır?', [
          ('Herkes', 'Görünen adın, fotoğrafın, rolün, il ve ilçen, hakkında yazın, rozetlerin, değerlendirmelerin, son görülme zamanın ve yayındaki ilanların. İlanın haritada yaklaşık 1 km hassasiyetle gösterilir.'),
          ('Diğer üyeler', 'Telefonunu yalnızca sen "Telefonumu göster" ayarını açarsan, giriş yapmış üyeler görür. Yazıştığın kişi mesajlarını, tekliflerini ve gönderdiğin dosyaları görür. Acil veteriner çağrında telefonun ve tam konumun yalnızca çağrılan veterinerlere gösterilir.'),
          ('Ekibimiz', 'İlanları, doğrulama belgelerini, destek taleplerini, şikâyetleri ve uyuşmazlıkları inceler. Yönetim panelinde sohbetler ve sürü dosyaları görünmez; yalnızca şikâyet edilen mesaj incelenir.'),
          ('Altyapı sağlayıcımız', 'Veri tabanı, dosya ve üyelik altyapımızı Supabase sağlar. Verilerin Almanya’nın Frankfurt kentindeki sunucularda saklanır; bu, KVKK’nın 9. maddesi kapsamında yurt dışına aktarımdır. Hesap onayı, şifre yenileme ve SMS kodu iletileri de bu altyapının kullandığı ileti sağlayıcıları üzerinden gider.'),
          ('Harita ve simgeler', 'Harita görüntüleri OpenStreetMap, emoji gibi özel simgelerin yazı tipi Google sunucularından yüklenir. Bu sırada IP adresin o sunuculara iletilir.'),
          if (config.escrowEnabled) ('Ödeme kuruluşu', 'Emanet ödemede ödeme bilgilerin lisanslı ödeme kuruluşu tarafından işlenir; kart bilgini biz görmeyiz ve saklamayız.'),
          ('Yetkili kurumlar', 'Yalnızca hukuken zorunlu olduğumuzda bilgi veririz.'),
          ('', 'Verilerini satmayız; sitede reklam ya da izleme aracı yoktur.'),
        ]),
        ('Ne kadar süre saklıyoruz?', [
          ('Hesap, ilan, sürü ve favori kayıtların', 'Sen silene ya da hesabını kapatana kadar.'),
          ('Doğrulama belgelerin', 'Sen silene ya da hesabını kapatana kadar. İnceleme bitince Güven Sistemi sayfasından silebilirsin; rozetin kalır.'),
          ('Bildirimler', '180 gün.'),
          ('Baktığın ilanların kaydı', 'En çok 3 ay. İlan sahibine yalnızca kimlik içermeyen günlük toplam kalır.'),
          ('Kötüye kullanım sayaçları', '2 gün.'),
          ('Ekibimizin yaptığı işlemlerin kaydı', 'Yaklaşık 2 yıl.'),
          ('Mesaj, teklif, uyuşmazlık, emanet ve telefon görüntüleme kayıtları', 'Karşı tarafın haklarını da ilgilendirdiği için kendiliğinden silinmez. Silinmelerini bizden isteyebilirsin; saklamamız gereken bir neden kalmadıysa sileriz.'),
        ]),
        ('Hesabını kapatınca ne olur?', [
          ('', 'Hesabını Profil > Ayarlar > Hesabımı Sil ile kendin kapatabilirsin. Askıya alınmış ya da süren bir uyuşmazlığı veya emanet işlemi olan hesap, inceleme bitince kapatılabilir. Ekibi olan bir kurumun sahibiysen önce kurumu devretmen ya da kapatman gerekir.'),
          ('Hemen silinir', 'Ad soyad, e-posta, telefon, şifre, profil fotoğrafı, hakkında yazısı, il ve ilçen ile oturumların; ilanlarındaki adres notu ve tam konum; seni ekibine çağıran kurumların davetindeki adın ve e-postan; sürü kayıtların, favorilerin, kayıtlı aramaların, hesaplamaların, bildirimlerin, eğitim kayıtların ve sonuçlanan destek taleplerin; doğrulama belgelerin ile ilan, profil, kurum, sohbet, sürü, destek ve uyuşmazlık için yüklediğin dosyalar.'),
          ('Adın olmadan kalır', 'Yayından kaldırılan ilanların (yaklaşık konumuyla), mesajların, tekliflerin, değerlendirmelerin, soruların, yanıt bekleyen destek taleplerin, uyuşmazlık ve emanet kayıtların. Karşı taraf seni "Ayrılmış üye" olarak görür.'),
        ]),
        ('Tarayıcında ne saklanır?', [
          ('', 'Oturum anahtarın, tema seçimin, seçtiğin konum ve üye olmadan eklediğin favoriler. Hepsi sitenin çalışması içindir; reklam ya da izleme çerezi kullanmıyoruz.'),
        ]),
        ('Hakların', [
          ('', 'KVKK’nın 11. maddesine göre verilerinin işlenip işlenmediğini ve hangi amaçla kullanıldığını öğrenebilir, yurt içinde ve yurt dışında kimlere aktarıldığını sorabilir, yanlış ya da eksik olanların düzeltilmesini, işlenme nedeni kalmayanların silinmesini ve bunların aktarıldığı kişilere bildirilmesini isteyebilirsin. Yalnızca otomatik sistemlerle yapılan bir inceleme aleyhine sonuç doğurursa itiraz edebilir, kanuna aykırı işleme yüzünden zarara uğrarsan zararının giderilmesini isteyebilirsin.'),
          ('Nasıl başvurursun?', '${config.supportEmail == null ? 'Yardım Merkezi’nden bize yazarak' : '${config.supportEmail} adresine e-posta göndererek'} ya da yukarıdaki posta adresine yazılı olarak. Başvurunu en geç 30 gün içinde, kural olarak ücretsiz yanıtlarız. Yanıtı yeterli bulmazsan Kişisel Verileri Koruma Kurulu’na şikâyet edebilirsin.'),
        ]),
      ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final body = tt.body.copyWith(color: c.textSecondary, height: 1.6);
    // Doldurulacak alanlar metinde de belli olsun.
    List<TextSpan> marked(String text) {
      final spans = <TextSpan>[];
      text.splitMapJoin(
        RegExp(r'\[[^\]]+\]'),
        onMatch: (m) {
          spans.add(TextSpan(text: m[0], style: TextStyle(color: c.warning, fontWeight: FontWeight.w700)));
          return '';
        },
        onNonMatch: (s) {
          spans.add(TextSpan(text: s));
          return '';
        },
      );
      return spans;
    }

    return PageBody(
      maxWidth: 900,
      children: [
        const PageHeader(title: 'KVKK Aydınlatma Metni', subtitle: 'Kişisel verilerini neden, nasıl ve ne kadar süre işlediğimiz', icon: AppIcons.shield),
        if (_controller.startsWith('[') || _address.startsWith('[')) ...[
          const Callout(
            title: 'Site sahibi tamamlamalı',
            text: 'Köşeli ayraçlı alanlar (veri sorumlusunun adı ya da unvanı ve açık adresi) henüz yazılmadı. Site üye kabul etmeden önce doldurulmalı; yurt dışına aktarım ve saklama süreleri için metin bir hukukçuya da gösterilmeli.',
            icon: AppIcons.warning,
            tone: Tone.warning,
          ),
          const SizedBox(height: 18),
        ],
        SelectionArea(
          child: Panel(
            padding: EdgeInsets.all(context.isMobile ? 20 : 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, (title, items)) in _sections(ref.watch(appConfigProvider).value ?? const AppConfig()).indexed) ...[
                  if (i > 0) const SizedBox(height: 28),
                  Semantics(header: true, child: Text(title, style: tt.h3)),
                  for (final (lead, text) in items)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text.rich(
                        TextSpan(children: [if (lead.isNotEmpty) TextSpan(text: lead.endsWith('?') ? '$lead ' : '$lead: ', style: tt.label.copyWith(color: c.textStrong)), ...marked(text)]),
                        style: body,
                      ),
                    ),
                ],
                const SizedBox(height: 28),
                Text('Sürüm 1 • 26 Aralık 2026', style: tt.caption.copyWith(color: c.textMuted)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
