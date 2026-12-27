// Depoların çağırdığı her veritabanı işlevi şemada var mı, parametre adları tutuyor mu?
// Kaynak dosyalar okunarak denetlenir; sunucuya bağlanılmaz.
import 'dart:io';

import 'package:test/test.dart';

String _read(String dir, String extension) {
  final files = [for (final f in Directory(dir).listSync(recursive: true)) if (f is File && f.path.endsWith(extension)) f]..sort((a, b) => a.path.compareTo(b.path));
  return files.map((f) => f.readAsStringSync()).join('\n');
}

/// [text] içinde [start] konumundaki parantezin eşine kadar olan bölüm.
String _balanced(String text, int start) {
  const pairs = {'(': 1, '{': 1, '[': 1, ')': -1, '}': -1, ']': -1};
  var depth = 0;
  for (var i = start; i < text.length; i++) {
    depth += pairs[text[i]] ?? 0;
    if (depth == 0) return text.substring(start + 1, i);
  }
  throw StateError('Kapanmayan parantez');
}

/// İşlev adı → (parametreler, varsayılanı olanlar). Sonraki dosyadaki tanım öncekinin yerine geçer.
Map<String, ({Set<String> all, Set<String> optional})> _functions() {
  final sql = _read('../../supabase/migrations', '.sql').replaceAll(RegExp(r'--[^\n]*'), '');
  return {
    for (final m in RegExp(r'create (?:or replace )?function public\.(\w+)\s*\(').allMatches(sql))
      m[1]!: () {
        final params = _balanced(sql, m.end - 1);
        final all = RegExp(r'(?:^|,)\s*(?:out |inout )?(p\w*)\s').allMatches(params).map((p) => p[1]!).toSet();
        return (all: all, optional: {for (final p in all) if (RegExp('\\b$p\\s[^,]*\\b(default|:=)').hasMatch(params)) p});
      }(),
  };
}

void main() {
  test('çağrılan her işlev ve parametresi şemada var', () {
    final functions = _functions();
    final dart = _read('lib', '.dart');
    final calls = RegExp(r"(?:callMapOrNull|callMap|callList|call<[^(]*>|_request)\(\s*'(\w+)'").allMatches(dart).toList();
    expect(calls.length, greaterThan(120), reason: 'çağrılar bulunamıyorsa desen güncellenmeli');
    expect(functions.length, greaterThan(140));
    final problems = <String>{};
    for (final call in calls) {
      final name = call[1]!;
      final f = functions[name];
      if (f == null) {
        problems.add('$name: şemada yok');
        continue;
      }
      // Hizmet talepleri ortak yardımcıdan geçer; gövde orada `p` içine konur.
      final sent = call[0]!.startsWith('_request') ? {'p'} : {for (final k in RegExp(r"'(p(?:_\w+)?)':").allMatches(_balanced(dart, dart.indexOf('(', call.start)))) k[1]!};
      problems.addAll([for (final p in sent.difference(f.all)) '$name: "$p" parametresi yok', for (final p in f.all.difference(f.optional).difference(sent)) '$name: zorunlu "$p" gönderilmiyor']);
    }
    expect(problems, isEmpty);
  });
}
