import 'dart:async';

import 'package:flutter/material.dart';

import '../../kit/kit.dart';

/// Uzun listenin son satırı: ekrana yaklaşınca devamını ister. Yüklenemezse durmadan yeniden
/// denemez, [label] düğmesini gösterir.
class LoadMore extends StatefulWidget {
  const LoadMore({super.key, required this.label, required this.onLoad});

  final String label;

  /// Yüklendiyse true döner.
  final Future<bool> Function() onLoad;

  @override
  State<LoadMore> createState() => _LoadMoreState();
}

class _LoadMoreState extends State<LoadMore> {
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_load()));
  }

  Future<void> _load() async {
    if (!mounted) return;
    if (_failed) setState(() => _failed = false);
    final ok = await widget.onLoad();
    if (!ok && mounted) setState(() => _failed = true);
  }

  @override
  Widget build(BuildContext context) => _failed
      ? Padding(
          padding: const EdgeInsets.all(12),
          child: Center(
            child: OutlinedButton(onPressed: _load, child: Text(widget.label)),
          ),
        )
      : const LoadingBox(height: 72);
}
