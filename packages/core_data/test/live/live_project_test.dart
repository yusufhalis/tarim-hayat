/// Gerçek Supabase projesinde uçtan uca kontrol: giriş, fotoğraf deposu, ilan,
/// arama, anlık mesajlaşma, özel dosyalar ve hesap silme.
///
/// Yalnızca `bash supabase/canli_kontrol.sh` ile çalışır; betik iki geçici üye
/// açar ve sonunda siler. Bilgi verilmemişse sınama atlanır.
@Timeout(Duration(minutes: 2))
library;

import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:supabase/supabase.dart';
import 'package:test/test.dart';

import '../integration/support.dart';

void main() {
  final env = Platform.environment;
  final url = env['TH_LIVE_URL'];

  test('gerçek proje uçtan uca çalışır', skip: url == null ? 'Gerçek proje bilgisi verilmedi' : false, () async {
    final ayar = BackendConfig(url: url!, key: env['TH_LIVE_KEY']!);
    SupabaseClient client() => SupabaseClient(ayar.url, ayar.key, authOptions: const AuthClientOptions(autoRefreshToken: false));
    final satici = client();
    final alici = client();
    final ziyaretci = client();
    addTearDown(() async {
      for (final c in [satici, alici, ziyaretci]) {
        // Sınama yarıda kalsa da depoda dosya bırakma.
        for (final kova in [FileBucket.listingPhotos, FileBucket.chatMedia]) {
          await c.files.removeAllMine(kova).catchError((Object _) {});
        }
        await c.dispose();
      }
    });

    // Giriş
    await AuthRepository(satici, ayar).signInWithPassword(env['TH_LIVE_USER1']!, env['TH_LIVE_PASSWORD']!);
    await AuthRepository(alici, ayar).signInWithPassword(env['TH_LIVE_USER2']!, env['TH_LIVE_PASSWORD']!);
    final ben = await satici.profiles.myAccount();
    expect(ben.displayName, 'Deneme S.');
    expect(ben.place?.provinceName, 'Erzurum');

    // Fotoğraf: büyük ve küçük hâli herkese açık adresten okunur
    final foto = await satici.listings.uploadPhoto(full: tinyJpeg, thumb: tinyJpeg, width: 1, height: 1);
    final yol = foto['path'] as String;
    for (final p in [yol, thumbPath(yol)]) {
      final istek = await HttpClient().getUrl(Uri.parse(satici.files.publicUrl(FileBucket.listingPhotos, p)));
      final yanit = await istek.close();
      expect(yanit.statusCode, 200, reason: 'fotoğraf adresi: $p');
      expect(yanit.headers.contentType?.mimeType, 'image/jpeg');
    }

    // İlan: açılır, metinle ve konumla bulunur, haritada görünür
    final ilan = await satici.listings.create({...listingBody(ListingKind.animal, title: 'Canlı kontrol düvesi'), 'photos': [foto]});
    expect(ilan.isOwner, isTrue);
    expect(ilan.photos.single.path, yol);
    final kimlik = ilan.listing.id;
    if (ilan.listing.status == ListingStatus.active) {
      final bulunan = await ziyaretci.listings.search(const ListingQuery(text: 'canli kontrol', kinds: [ListingKind.animal]));
      expect(bulunan.items.map((l) => l.id), contains(kimlik));
      expect(bulunan.items.first.seller?.displayName, 'Deneme S.');
      final yakin = await ziyaretci.listings.search(const ListingQuery(filters: {'lat': 39.9, 'lng': 41.27, 'radius_km': 60}));
      expect(yakin.items.map((l) => l.id), contains(kimlik), reason: 'PostGIS uzaklık araması');
      expect((await ziyaretci.listings.map(const ListingQuery())).map((l) => l.id), contains(kimlik));
    }
    await expectLater(ziyaretci.profiles.myAccount(), failsWith<UnauthorizedFailure>());

    // Anlık mesajlaşma: alıcı yazınca satıcının rozeti kendiliğinden değişir
    final ekran = containerFor(satici);
    ekran.listen(badgesProvider, (_, _) {});
    ekran.listen(realtimeHubProvider, (_, _) {});
    await ekran.read(badgesProvider.future);
    final sohbet = await alici.messaging.start(listingId: kimlik);
    // Kanal bağlanana dek yayın kaçabilir; ulaşana kadar en çok 4 mesaj denenir.
    Future<bool> bekle(bool Function() kosul, int saniye) async {
      for (var i = 0; i < saniye * 10; i++) {
        if (kosul()) return true;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      return false;
    }

    var ulasti = false;
    final sure = Stopwatch();
    for (var i = 1; i <= 4 && !ulasti; i++) {
      sure
        ..reset()
        ..start();
      await alici.messaging.send(clientId: '6f1d2c3b-4a59-4c1e-9f00-00000000009$i', conversationId: sohbet.id, body: 'Merhaba $i');
      ulasti = await bekle(() => (ekran.read(badgesProvider).value?.unreadMessages ?? 0) > 0, 8);
    }
    expect(ulasti, isTrue, reason: 'mesaj canlı ulaşmadı');
    printOnFailure('canlı mesaj ${sure.elapsedMilliseconds} ms');

    // Özel dosya: taraflar açabilir, ziyaretçi açamaz
    await alici.messaging.sendFile(sohbet.id, tinyJpeg, name: 'kupe.jpg', extension: 'jpg', contentType: 'image/jpeg');
    final ek = (await satici.messaging.messages(sohbet.id)).items.first.attachmentPath!;
    expect(await satici.files.signedUrl(FileBucket.chatMedia, ek), contains('token='));
    await expectLater(ziyaretci.files.signedUrl(FileBucket.chatMedia, ek), failsWith<AppFailure>());

    // Teklif ve acil çağrı gibi talepler aynı yoldan geçer
    final teklif = await alici.messaging.offer(amount: 80000, listingId: kimlik);
    expect((await satici.messaging.respond(teklif.id, accept: true)).status, OfferStatus.accepted);

    // Hesap silme, dosyaları da siler
    await alici.profiles.deleteAccount();
    await satici.profiles.deleteAccount();
  });
}
