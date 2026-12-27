import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

/// Açık sayfanın, tarayıcının geri tuşuna verdiği yanıtlar (ör. ilan formunda bir önceki adım);
/// sonuncusu geçerlidir. True dönerse sayfa değişmez. Sayfa kurulurken ekler, kapanırken çıkarır.
final pageBackHandlers = <Future<bool> Function()>[];

/// Tarayıcının geri tuşu önce açık pencereyi (form, menü, süzgeç) kapatır, sonra sayfaya sorulur;
/// sayfa ancak ikisi de tuşu üstlenmezse değişir.
class BackButtonGuard with WidgetsBindingObserver {
  final _open = <PopupRoute<dynamic>>[];
  late final GoRouter router;

  /// Açılan pencereleri izler; her gezgine bir tane verilir.
  NavigatorObserver observer() => _PopupObserver(_open);

  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) async {
    if (_open.isNotEmpty) {
      await _open.last.navigator!.maybePop();
    } else if (pageBackHandlers.isEmpty || !await pageBackHandlers.last()) {
      return false;
    }
    // Tarayıcının adresi bir adım geri gitti; ekrandaki sayfanınkine döndürülür.
    await SystemNavigator.routeInformationUpdated(uri: router.state.uri);
    return true;
  }
}

class _PopupObserver extends NavigatorObserver {
  _PopupObserver(this._open);

  final List<PopupRoute<dynamic>> _open;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute<dynamic>) _open.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _open.remove(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _open.remove(route);
}
