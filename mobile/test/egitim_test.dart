// Eğitim: ders ilerlemesi, seminer kaydı, uzmana soru ve yanıt.
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/kit/kit.dart';

import '../../apps/web/test/support/veri.dart' as veri;
import 'support/uygulama.dart';

const _refused = ValidationFailure(message: 'Bugün en çok 10 soru sorabilirsin.');
const _question = 'Mısır silajına kaç gün sonra başlayabilirim?';

/// Onay sayfasındaki düğme; aynı yazı arkadaki ekranda da olabilir.
Finder _inSheet(String label) => find.descendant(of: find.byType(AppSheet), matching: find.text(label));

void main() {
  testWidgets('"Tamamladım" sunucuya yazılır ve sıradaki bölüme geçilir; kaydedilemezse bölümde kalınır', (t) async {
    final app = await openApp(t, '/egitim/kurs/buzagi-bakimi');
    expect(find.text('BÖLÜM 2 / 3'), findsOne, reason: 'tamamlanmamış ilk bölümden başlar');

    app.server.refusals['setLessonDone'] = const NetworkFailure();
    await press(t, 'Tamamladım');
    expect(find.text('BÖLÜM 2 / 3'), findsOne);

    app.server.refusals.clear();
    app.server.calls.clear();
    await press(t, 'Tamamladım');
    expect(app.server.called('setLessonDone'), ['setLessonDone(d2, done: true)']);
    expect(app.server.called('course'), hasLength(1), reason: 'ilerleme çubuğu tazelenir');
    expect(find.text('BÖLÜM 3 / 3'), findsOne);

    // Bitmiş bölüm geri alınabilir.
    await press(t, 'Bölümler');
    await press(t, 'Ağız sütü neden ilk iki saatte verilmeli?');
    await press(t, 'Geri Al');
    expect(app.server.called('setLessonDone').last, 'setLessonDone(d1, done: false)');
    expect(find.text('BÖLÜM 1 / 3'), findsOne);
  });

  testWidgets('son bölüm bitince ders kutlanır', (t) async {
    const x = veri.course;
    final server = FakeServer()
      ..answers['course'] = Course(
        id: x.id,
        slug: x.slug,
        title: x.title,
        category: x.category,
        level: x.level,
        enrolled: true,
        lessons: const [
          Lesson(id: 'd1', title: 'İlk bölüm', minutes: 5, done: true),
          Lesson(id: 'd2', title: 'Son bölüm', minutes: 5),
        ],
      );
    await openApp(t, '/egitim/kurs/${x.slug}', server: server);
    await press(t, 'Tamamladım');
    expect(toast('Tebrikler, dersin tamamını bitirdin!'), findsOne);
    expect(find.text('Son bölüm'), findsOne);
  });

  testWidgets('ders listeden, seminer kaydı takvimden ancak onayla silinir', (t) async {
    final app = await openApp(t, '/egitim-danismanlik');
    Future<void> leaveCourse() async {
      await tap(t, find.text(veri.course.title).last);
      await press(t, 'Listemden Çıkar');
    }

    await leaveCourse();
    await press(t, 'Vazgeç');
    expect(app.server.called('enroll'), isEmpty);
    await leaveCourse();
    await press(t, 'Çıkar');
    expect(app.server.called('enroll'), ['enroll(k1, on: false)']);

    await press(t, 'Seminerler');
    await press(t, 'Kaydımı Sil');
    expect(app.server.called('registerWebinar'), isEmpty);
    await tap(t, _inSheet('Kaydımı Sil'));
    await press(t, 'Katıl');
    expect(app.server.called('registerWebinar'), ['registerWebinar(w1, on: false)', 'registerWebinar(w2, on: true)']);
  });

  testWidgets('soru seçilen alanla gider; reddedilirse ve sayfa kapanırsa yazılan kaybolmaz', (t) async {
    final app = await openApp(t, '/egitim-danismanlik');
    await press(t, 'Uzmana Sor');
    await press(t, 'Soru Sor');
    await tap(t, _inSheet('Ziraat'));
    await t.enterText(find.byType(TextField), 'Silaj?');
    await press(t, 'Soruyu Yayınla');
    expect(find.text('Biraz daha ayrıntı yaz.'), findsOne);
    expect(app.server.called('ask'), isEmpty);

    app.server.refusals['ask'] = _refused;
    await t.enterText(find.byType(TextField), '  $_question ');
    await press(t, 'Soruyu Yayınla');
    expect(find.text(_refused.message), findsOne);
    await app.back();
    await press(t, 'Soru Sor');
    expect(_inSheet('  $_question '), findsOne);

    app.server.refusals.clear();
    app.server.calls.clear();
    await press(t, 'Soruyu Yayınla');
    expect(app.server.called('ask'), ['ask(agronomy, $_question)']);
    expect(app.location, '/egitim/soru/q1');
    expect(toast('Sorun yayınlandı'), findsOne);

    await app.back();
    await press(t, 'Soru Sor');
    expect(find.textContaining(_question), findsNothing, reason: 'gönderilen soru yeniden önerilmez');
  });

  testWidgets('soru alanı süzgeci listeyi o alanla ister', (t) async {
    final app = await openApp(t, '/egitim-danismanlik');
    await press(t, 'Uzmana Sor');
    await tap(t, find.widgetWithText(ChoicePill, 'Ziraat'));
    expect(app.server.called('questions'), contains('questions(agronomy, 1)'));
  });

  testWidgets('yanıt sunucuya gider, reddedilirse sayfa açık kalır; kendi sorusu onayla silinir', (t) async {
    final app = await openApp(t, '/egitim-danismanlik');
    await press(t, 'Uzmana Sor');
    await press(t, veri.question.body);
    app.server.refusals['answer'] = _refused;
    await press(t, 'Yanıtla');
    await t.enterText(find.byType(TextField), 'Şarbon aşısını yaptır.');
    await tap(t, _inSheet('Yanıtla'));
    expect(_inSheet(_refused.message), findsOne);
    expect(_inSheet('Şarbon aşısını yaptır.'), findsOne);

    app.server.refusals.clear();
    app.server.calls.clear();
    await tap(t, _inSheet('Yanıtla'));
    expect(app.server.called('answer'), ['answer(q1, Şarbon aşısını yaptır.)']);
    expect(app.server.called('question'), hasLength(1), reason: 'yeni yanıt görünsün');
    expect(toast('Yanıtın yayınlandı.'), findsOne);

    await press(t, '#Soruyu sil');
    expect(app.server.called('deleteQuestion'), isEmpty);
    await press(t, 'Sil');
    expect(app.server.called('deleteQuestion'), ['deleteQuestion(q1)']);
    expect(app.location, '/egitim-danismanlik');
  });

  testWidgets('ziyaretçi okur; ilerleme, seminer ve soru için girişe yönlendirilir', (t) async {
    final server = FakeServer.visitor();
    final app = await openApp(t, '/egitim/soru/q1', server: server);
    expect(find.text('Yanıt yazmak için giriş yap'), findsOne);
    expect(find.text('Yanıtla'), findsNothing);

    for (final (path, labels) in const [
      ('/egitim/kurs/buzagi-bakimi', ['Tamamladım']),
      ('/egitim-danismanlik', ['Seminerler', 'Katıl']),
      ('/egitim-danismanlik', ['Uzmana Sor', 'Soru Sor']),
    ]) {
      final app = await openApp(t, path, server: server);
      for (final label in labels) {
        await press(t, label);
      }
      expect(app.location, '/giris', reason: labels.last);
      await app.back();
      expect(app.location, path);
    }
    for (final call in ['setLessonDone', 'registerWebinar', 'ask']) {
      expect(app.server.called(call), isEmpty);
    }
  });
}
