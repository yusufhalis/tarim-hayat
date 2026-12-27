import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../kit/kit.dart';

/// Gönderilmemiş soru ya da yanıt.
class Draft {
  final text = TextEditingController();
  final topic = ValueNotifier(QuestionTopic.vet);

  /// Yanıtı yolda kaybolan soru yeniden gönderilirse iki kez yayınlanmaz.
  String requestId = const Uuid().v4();

  /// Gönderildi; sıradaki soru yeni kimlikle gider.
  void clear() {
    text.clear();
    requestId = const Uuid().v4();
  }

  void dispose() {
    text.dispose();
    topic.dispose();
  }
}

/// Taslaklar: yeni sorununki boş anahtarla, yanıtınki sorunun kimliğiyle durur. Yazma sayfası
/// yanlışlıkla kapansa ya da ekrandan çıkılsa da yazılanlar kaybolmaz; hesap değişince silinir.
final draftProvider = Provider.family<Draft, String>((ref, _) {
  ref.watch(currentUserIdProvider);
  final draft = Draft();
  ref.onDispose(draft.dispose);
  return draft;
});

/// Soru ya da yanıt yazma sayfası. Gönderilince [send]'in sonucu, vazgeçilince null döner;
/// sunucu kabul etmezse sayfa ve yazılanlar yerinde kalır.
Future<T?> composeSheet<T>(
  BuildContext context, {
  required Draft draft,
  required String title,
  required String subtitle,
  required String hint,
  required String submit,
  required ({int min, int max}) length,
  required Future<T> Function(String body) send,
  Widget? top,
}) => showAppSheet<T>(
  context,
  (_) => _ComposeSheet<T>(
    draft: draft,
    title: title,
    subtitle: subtitle,
    hint: hint,
    submit: submit,
    length: length,
    send: send,
    top: top,
  ),
);

class _ComposeSheet<T> extends StatefulWidget {
  const _ComposeSheet({
    required this.draft,
    required this.title,
    required this.subtitle,
    required this.hint,
    required this.submit,
    required this.length,
    required this.send,
    required this.top,
  });

  final Draft draft;
  final String title;
  final String subtitle;
  final String hint;
  final String submit;
  final ({int min, int max}) length;
  final Future<T> Function(String body) send;

  /// Yazı alanının üstündeki seçim.
  final Widget? top;

  @override
  State<_ComposeSheet<T>> createState() => _ComposeSheetState<T>();
}

class _ComposeSheetState<T> extends State<_ComposeSheet<T>> {
  bool _busy = false;

  /// Yazının kendisindeki eksik.
  String? _problem;

  /// Sunucunun verdiği hata.
  String? _error;

  Future<void> _send() async {
    final body = widget.draft.text.text.trim();
    if (body.length < widget.length.min) {
      setState(() => _problem = body.isEmpty ? 'Önce bir şeyler yaz.' : 'Biraz daha ayrıntı yaz.');
      return;
    }
    setState(() {
      _busy = true;
      _problem = _error = null;
    });
    try {
      final result = await widget.send(body);
      if (mounted) Navigator.of(context).pop(result);
    } on Object catch (e, st) {
      if (e is! AppFailure) FlutterError.reportError(FlutterErrorDetails(exception: e, stack: st));
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = AppFailure.from(e).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Gönderim sürerken sayfa yanlışlıkla kapanmasın; sonuç görünmeden kaybolurdu.
    canPop: !_busy,
    child: AppSheet(
      title: widget.title,
      subtitle: widget.subtitle,
      actions: [FilledButton(onPressed: _busy ? null : _send, child: Text(_busy ? 'Bekle…' : widget.submit))],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.top case final top?) ...[top, const SizedBox(height: 14)],
          TextField(
            controller: widget.draft.text,
            autofocus: true,
            minLines: 4,
            maxLines: 9,
            maxLength: widget.length.max,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            style: context.tt.body.copyWith(color: context.c.text),
            onChanged: (_) {
              if (_problem != null) setState(() => _problem = null);
            },
            decoration: InputDecoration(hintText: widget.hint, errorText: _problem),
          ),
          if (_error case final error?) SheetError(error),
        ],
      ),
    ),
  );
}
