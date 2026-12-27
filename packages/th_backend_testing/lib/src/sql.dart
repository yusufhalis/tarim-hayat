import 'package:postgres/postgres.dart';

/// `$1`, `$2` … yazımlı sorguyu istemcinin `@1`, `@2` yazımına çevirir
/// (istemci `$` işaretini `$$ … $$` metni sanıyor).
Sql numbered(String query) => Sql.indexed(query.replaceAllMapped(RegExp(r'\$(\d+)'), (m) => '@${m[1]}'));
