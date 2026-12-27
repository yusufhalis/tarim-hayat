import 'package:flutter/material.dart';

import '../../kit/kit.dart';

/// Uzun listenin son ögesi: listenin sonuna yaklaşılınca kurulur ve sıradaki sayfayı ister.
/// Yüklenemezse düğmeyle yeniden denenir.
class LoadMore extends StatefulWidget {
  const LoadMore({super.key, required this.onLoad, this.failed = false});

  final VoidCallback onLoad;
  final bool failed;

  @override
  State<LoadMore> createState() => _LoadMoreState();
}

class _LoadMoreState extends State<LoadMore> {
  @override
  void initState() {
    super.initState();
    if (widget.failed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onLoad();
    });
  }

  @override
  Widget build(BuildContext context) => widget.failed
      ? Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Center(
            child: OutlinedButton(onPressed: widget.onLoad, child: const Text('Devamını Yükle')),
          ),
        )
      : const LoadingBox(height: 76);
}
