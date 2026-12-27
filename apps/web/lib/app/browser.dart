// Tarayıcıya özgü işler. Testler Dart sanal makinesinde koştuğu için orada
// yerine boş uygulama gelir.
export 'browser_stub.dart' if (dart.library.js_interop) 'browser_web.dart';
