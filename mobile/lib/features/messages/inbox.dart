import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'offers.dart';
import 'talk_list.dart';
import 'talks.dart';

/// Mesaj ve teklif merkezi. Açık bölüm adrestedir: `?sekme=teklif`, `?sekme=arsiv`.
class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key, this.tab});

  final String? tab;

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> {
  static const _tabs = [null, 'teklif', 'arsiv'];

  final _scroll = ScrollController();
  final _search = TextEditingController();
  late final AppLifecycleListener _lifecycle;
  Timer? _typing;
  bool _searching = false;
  String _query = '';

  /// `received` ya da `sent`.
  String _box = 'received';
  bool? _visible;

  int get _tab => _tabs.contains(widget.tab) ? _tabs.indexOf(widget.tab) : 0;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (_visible ?? false) _reload();
      },
    );
  }

  /// Sekmeye ya da açılan sohbetten buraya dönünce liste tazelenir.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible && _visible == false) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _reload();
      });
    }
    _visible = visible;
  }

  @override
  void didUpdateWidget(InboxScreen old) {
    super.didUpdateWidget(old);
    if (old.tab != widget.tab && _scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _typing?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Görünen listelerin ilk sayfasını yeniden okur; kaydırılan yer değişmez.
  void _reload() => ref
    ..invalidate(badgesProvider)
    ..invalidate(conversationsProvider)
    ..invalidate(archivedConversationsProvider)
    ..invalidate(offersProvider);

  Future<void> _refresh() async {
    _reload();
    ref
      ..invalidate(olderTalksProvider)
      ..invalidate(olderOffersProvider);
    await runAction(
      context,
      () => switch (_tab) {
        1 => ref.read(offersProvider(_box).future),
        2 => ref.read(archivedConversationsProvider(_query).future),
        _ => ref.read(conversationsProvider(_query).future),
      },
    );
  }

  void _type(String text) {
    _typing?.cancel();
    _typing = Timer(Duration(milliseconds: text.isEmpty ? 0 : 350), () {
      if (mounted) setState(() => _query = text.trim());
    });
  }

  void _closeSearch() {
    _typing?.cancel();
    _search.clear();
    setState(() {
      _searching = false;
      _query = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(isSignedInProvider)) {
      return const AppPage(
        title: 'Mesajlar',
        children: [
          SignInPanel(
            title: 'Mesajların burada',
            text: 'Satıcılarla yazışmak ve tekliflerini yönetmek için giriş yap.',
            icon: AppIcons.messages,
          ),
        ],
      );
    }
    final badges = ref.watch(badgesProvider).value;
    String counted(String label, int? count) => switch (count ?? 0) {
      0 => label,
      > 99 => '$label (99+)',
      final n => '$label ($n)',
    };
    final offers = _tab == 1;
    final searching = _searching && !offers;
    return PopScope(
      // Geri tuşu önce aramayı kapatır.
      canPop: !searching,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _closeSearch();
      },
      child: AppPage(
        title: 'Mesajlar',
        controller: _scroll,
        onRefresh: _refresh,
        actions: [
          if (!offers)
            searching
                ? IconButton(tooltip: 'Aramayı kapat', onPressed: _closeSearch, icon: const Icon(AppIcons.close))
                : IconButton(
                    tooltip: 'Sohbet ara',
                    onPressed: () => setState(() => _searching = true),
                    icon: const Icon(AppIcons.search),
                  ),
        ],
        header: Padding(
          padding: const EdgeInsets.fromLTRB(kGutter, 10, kGutter, 12),
          child: Column(
            children: [
              PillTabs(
                labels: [counted('Sohbet', badges?.unreadMessages), counted('Teklif', badges?.pendingOffers), 'Arşiv'],
                index: _tab,
                onChanged: (i) => context.go(i == 0 ? '/mesajlar' : '/mesajlar?sekme=${_tabs[i]}'),
              ),
              if (searching)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: SearchField(controller: _search, hint: 'Sohbet ara', onChanged: _type, autofocus: true),
                ),
            ],
          ),
        ),
        slivers: [
          if (offers) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: PillRow(
                  children: [
                    ChoicePill(
                      label: counted('Gelen', badges?.pendingOffers),
                      selected: _box == 'received',
                      onTap: () => setState(() => _box = 'received'),
                    ),
                    ChoicePill(
                      label: 'Gönderilen',
                      selected: _box == 'sent',
                      onTap: () => setState(() => _box = 'sent'),
                    ),
                  ],
                ),
              ),
            ),
            OfferList(_box, key: ValueKey(_box)),
          ] else
            TalkList(query: _query, archived: _tab == 2),
        ],
      ),
    );
  }
}
