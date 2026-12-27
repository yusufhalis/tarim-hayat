import 'dart:convert';

import 'package:crypto/crypto.dart';

String _b64(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

String _sign(String input, String secret) => _b64(Hmac(sha256, utf8.encode(secret)).convert(utf8.encode(input)).bytes);

/// HS256 imzalı belirteç üretir.
String signJwt(Map<String, Object?> claims, String secret) {
  final head = _b64(utf8.encode(jsonEncode({'alg': 'HS256', 'typ': 'JWT'})));
  final body = _b64(utf8.encode(jsonEncode(claims)));
  return '$head.$body.${_sign('$head.$body', secret)}';
}

/// Belirteci doğrular; imza ya da süre geçersizse `null`.
Map<String, dynamic>? verifyJwt(String token, String secret) {
  final parts = token.split('.');
  if (parts.length != 3 || _sign('${parts[0]}.${parts[1]}', secret) != parts[2]) return null;
  final claims = (jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1])))) as Map).cast<String, dynamic>();
  final exp = claims['exp'];
  if (exp is int && exp * 1000 < DateTime.now().millisecondsSinceEpoch) return null;
  return claims;
}
