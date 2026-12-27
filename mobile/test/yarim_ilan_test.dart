// Yarım kalan ilan: Android uygulamayı kapatsa da yazılanlar ve fotoğraflar kaybolmamalı, ilan iki kez açılmamalı.
import 'dart:async';
import 'dart:convert';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/device.dart';
import 'package:mobile/features/create/draft.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../apps/web/test/support/veri.dart' as veri;
import 'support/uygulama.dart';

const _key = 'th_yarim_ilan';
const _title = 'Satılık Simental düve';
const _photo = 'assets/images/guven.jpg';

/// Telefonda duran form; yoksa null.
Future<JsonMap?> _stored() async =>
    jsonDecode((await SharedPreferences.getInstance()).getString(_key) ?? 'null') as JsonMap?;

/// Uygulama arka plana gider ve geri gelir; form giderken yazılır.
Future<void> _leaveAndReturn(WidgetTester t) async {
  const hidden = [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused];
  for (final state in [...hidden, ...hidden.reversed.skip(1), AppLifecycleState.resumed]) {
    t.binding.handleAppLifecycleStateChanged(state);
  }
  await settle(t);
}

/// Kamera ve galeri [answer] ile yanıt verir.
void _camera(WidgetTester t, Future<Object?> Function(String method) answer) => t.binding.defaultBinaryMessenger
    .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/image_picker'), (call) => answer(call.method));

/// Fotoğraf gerçek dosyadan okunup ayrı iş parçacığında küçültülür; [done] olana kadar bekler.
Future<void> _waitPhoto(WidgetTester t, bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await t.pump();
  }
  await settle(t);
}

/// Bilgileri yazılmış, fotoğraf adımında duran yeni ilan.
Future<App> _atPhotos(WidgetTester t) async {
  final app = await openApp(t, '/ilan-ver?tur=animal');
  await t.enterText(field('İlan başlığı'), _title);
  await t.ensureVisible(field('Fiyat'));
  await t.enterText(field('Fiyat'), '85.000');
  await press(t, 'Devam Et');
  expect(find.text('Fotoğraf Ekle'), findsOne);
  return app;
}

void main() {
  for (final kind in ListingKind.values) {
    test('form telefondan eksiksiz geri gelir: ${kind.name}', () {
      final full = ListingDraft(kind, edited: veri.detail(kind, mine: true));
      final text = jsonEncode(full.toJson());
      final back = ListingDraft(kind, unfinished: jsonDecode(text) as JsonMap);
      expect(jsonEncode(back.toJson()), text);
      expect(back.isChanged, isTrue);
    });
  }

  testWidgets('uygulama kapanınca form durur, kaldığı adımdan sürer, aynı kimlikle bir kez yayınlanır', (t) async {
    await _atPhotos(t);
    expect(await _stored(), isNull);
    await _leaveAndReturn(t);
    final left = (await _stored())!;
    expect((left['title'], left['step'], left['picking']), (_title, 1, false));

    final app = await openApp(t, '/ilan-ver', prefs: {_key: jsonEncode(left)});
    expect(find.text('Yarım kalan ilanın var'), findsOne);
    expect(find.textContaining('"$_title"'), findsOne);
    await press(t, 'Kaldığım Yerden Devam Et');
    expect(find.text('Fotoğraf Ekle'), findsOne);
    await press(t, 'Devam Et');
    await press(t, 'İlanı Yayınla');
    final body = app.server.bodies['create']! as Map;
    expect((body['title'], body['price'], body['client_id']), (_title, 85000, left['client_id']));
    expect(app.server.called('create'), hasLength(1));
    expect(await _stored(), isNull);
  });

  testWidgets('kamera açıkken kapanırsa çekilen fotoğrafla kendiliğinden açılır', (t) async {
    await _atPhotos(t);
    _camera(t, (_) => Completer<Object?>().future);
    await press(t, 'Fotoğraf Çek');
    final left = (await _stored())!;
    expect(left['picking'], isTrue);

    final app = await openApp(t, '/ana-sayfa', prefs: {_key: jsonEncode(left)}, lost: [XFile(_photo)]);
    expect(app.location, '/ilan-ver?taslak=1');
    await _waitPhoto(t, () => app.server.called('uploadPhoto').isNotEmpty);
    expect(find.text('1/6'), findsOne);
    await press(t, 'Devam Et');
    await press(t, 'İlanı Yayınla');
    final body = app.server.bodies['create']! as Map;
    expect((body['title'], (body['photos'] as List).length), (_title, 1));
    expect(await _stored(), isNull);
  });

  testWidgets('kamera açıkken biten yükleme de telefondaki forma yazılır', (t) async {
    final app = await _atPhotos(t);
    _camera(t, (method) async => method == 'pickMultiImage' ? [_photo] : Completer<Object?>().future);
    await press(t, 'Galeriden Seç');
    await press(t, 'Fotoğraf Çek');
    await _waitPhoto(t, () => app.server.called('uploadPhoto').isNotEmpty);
    expect(((await _stored())!['photos'] as List).cast<JsonMap>().map((p) => p['path']), ['me/foto1.jpg']);
  });

  group('silinir:', () {
    const photos = [
      {'path': 'me/a.jpg', 'width': 4, 'height': 3},
    ];
    Future<JsonMap> left(WidgetTester t, {bool uncertain = false}) async {
      await _atPhotos(t);
      await _leaveAndReturn(t);
      return {...(await _stored())!, 'photos': photos, 'uncertain': uncertain};
    }

    testWidgets('yeni ilana başlayınca fotoğraflarıyla birlikte', (t) async {
      final app = await openApp(t, '/ilan-ver?tur=feed', prefs: {_key: jsonEncode(await left(t))});
      expect(find.textContaining('1 fotoğrafın'), findsOne);
      await press(t, 'Yeni İlana Başla');
      expect(await _stored(), isNull);
      expect(app.server.called('remove').single, contains('me/a.jpg'));
      expect(t.widget<EditableText>(field('İlan başlığı')).controller.text, isEmpty);
    });

    testWidgets('yayınlanmış olabilecek ilanın fotoğraflarına dokunulmaz', (t) async {
      final form = jsonEncode(await left(t, uncertain: true));
      final app = await openApp(t, '/ilan-ver', prefs: {_key: form});
      await press(t, 'Yeni İlana Başla');
      expect(await _stored(), isNull);
      expect(app.server.called('remove'), isEmpty);
    });

    testWidgets('formdan vazgeçince', (t) async {
      final app = await _atPhotos(t);
      await _leaveAndReturn(t);
      expect(await _stored(), isNotNull);
      await app.back();
      await app.back();
      await press(t, 'Çık');
      expect(app.location, '/ana-sayfa');
      expect(await _stored(), isNull);
    });
  });

  testWidgets('başka üyenin yarım ilanı gösterilmez', (t) async {
    await _atPhotos(t);
    await _leaveAndReturn(t);
    final other = {...(await _stored())!, 'user': 'u9'};
    await openApp(t, '/ilan-ver', prefs: {_key: jsonEncode(other)});
    expect(find.text('Yarım kalan ilanın var'), findsNothing);
    expect(field('İlan başlığı'), findsOne);
  });
}
