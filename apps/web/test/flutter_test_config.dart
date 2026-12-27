import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:th_testing/th_testing.dart';

/// Bütün test dosyalarından önce çalışır: gerçek yazı tipleri yüklenmezse metin
/// genişlikleri yanlış olur ve taşmalar yakalanamaz.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  setUpAll(loadAppFonts);
  // Üstü kapalı ya da ekran dışındaki düğmeye dokunan test sessizce geçmesin.
  WidgetController.hitTestWarningShouldBeFatal = true;
  await testMain();
}
