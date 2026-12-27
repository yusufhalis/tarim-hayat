import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/icons.dart';
import 'feedback.dart';

/// Yazışma balonları (uyuşmazlık ve destek talebi).
class ThreadMessages extends StatelessWidget {
  const ThreadMessages(this.messages, {super.key});

  final List<ThreadMessage> messages;

  /// Üyeler açıkça işaretlenir ki görünen adını ekibinkine benzeten biri destek sanılmasın.
  String _author(ThreadMessage m) {
    if (m.isMine) return 'Sen';
    if (m.isStaff) return 'TarımHayat Destek';
    return switch (m.author) {
      null => 'Üye',
      'Ayrılmış üye' => 'Ayrılmış üye',
      final name => '$name (üye)',
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final m in messages)
          Align(
            alignment: m.isMine ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 560),
              margin: const EdgeInsets.symmetric(vertical: 5),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: m.isMine ? c.brandSoft : (m.isStaff ? c.skySoft : c.fill),
                borderRadius: ThRadius.brMd,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_author(m)}  •  ${Fmt.dateTime(m.createdAt)}',
                    style: tt.caption.copyWith(color: m.isStaff ? c.sky : c.textMuted),
                  ),
                  const SizedBox(height: 3),
                  SelectableText(m.body, style: tt.body.copyWith(color: c.text)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Yanıt kutusu; gönderilemezse yazılan metin yerinde kalır.
class ReplyBox extends StatefulWidget {
  const ReplyBox({
    super.key,
    required this.onSend,
    this.hint = 'Mesajını yaz',
    this.button = 'Gönder',
    this.minLength = 1,
    this.maxLength = 3000,
  });

  /// Gönderildiyse true döner.
  final Future<bool> Function(String text) onSend;
  final String hint;
  final String button;
  final int minLength;
  final int maxLength;

  @override
  State<ReplyBox> createState() => _ReplyBoxState();
}

class _ReplyBoxState extends State<ReplyBox> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.length < widget.minLength) {
      showToast(context, text.isEmpty ? 'Önce bir şeyler yaz.' : 'Biraz daha ayrıntı yaz.', icon: AppIcons.info);
      return;
    }
    if (await widget.onSend(text) && mounted) _text.clear();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      TextField(
        controller: _text,
        minLines: 2,
        maxLines: 8,
        inputFormatters: [LengthLimitingTextInputFormatter(widget.maxLength)],
        decoration: InputDecoration(hintText: widget.hint),
      ),
      const SizedBox(height: 10),
      ActionButton(label: widget.button, icon: AppIcons.send, onPressed: _send),
    ],
  );
}
