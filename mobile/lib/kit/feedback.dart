import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:go_router/go_router.dart';

import '../app/icons.dart';
import 'basics.dart';
import 'sheets.dart';

/// Ekranın altında kısa bilgi balonu. Alt sayfadan çağrılınca hem onda hem arkadaki sayfada çıkar:
/// alt sayfa hemen kapansa da haber ekranda kalır.
void showToast(BuildContext context, String text, {IconData icon = AppIcons.checkCircle}) {
  final c = context.c;
  final toast = SnackBar(
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    backgroundColor: c.surfaceRaised,
    elevation: 8,
    shape: RoundedRectangleBorder(
      borderRadius: ThRadius.brMd,
      side: BorderSide(color: c.border),
    ),
    content: Row(
      children: [
        Icon(icon, color: c.brandText, size: 21),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, style: context.tt.body.copyWith(color: c.text)),
        ),
      ],
    ),
  );
  final page = Navigator.of(context, rootNavigator: true).context;
  for (final messenger in {ScaffoldMessenger.of(context), ScaffoldMessenger.of(page)}) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(toast);
  }
}

/// Oturum açık değilse giriş ekranını açar ve false döner; girişten sonra aynı ekrana dönülür.
bool requireSignIn(BuildContext context, WidgetRef ref, [String text = 'Bunun için önce giriş yapmalısın.']) {
  if (ref.read(isSignedInProvider)) return true;
  _askSignIn(context, text);
  return false;
}

/// Giriş ekranını nedeniyle açar. Neden yalnızca sayfada gösterilir: alt sayfanınki girişten dönülünce de dururdu.
void _askSignIn(BuildContext context, String text) {
  showToast(Navigator.of(context, rootNavigator: true).context, text, icon: AppIcons.lock);
  unawaited(context.push('/giris'));
}

/// Bir kullanıcı eylemini çalıştırır. Hata olursa nedenini gösterip false döner;
/// oturum gerekiyorsa giriş ekranını açar.
Future<bool> runAction(BuildContext context, Future<void> Function() action, {String? success}) async {
  try {
    await action();
    if (success != null && context.mounted) showToast(context, success);
    return true;
  } on UnauthorizedFailure catch (e) {
    if (context.mounted) _askSignIn(context, e.message);
  } on AppFailure catch (e) {
    if (context.mounted) showToast(context, e.message, icon: AppIcons.warning);
  } on Object catch (e, st) {
    FlutterError.reportError(FlutterErrorDetails(exception: e, stack: st));
    if (context.mounted) showToast(context, AppFailure.from(e).message, icon: AppIcons.warning);
  }
  return false;
}

/// İş bitene kadar kendini kilitleyen düğme (aynı istek iki kez gitmez).
class ActionButton extends StatefulWidget {
  const ActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.style,
    this.outlined = false,
  });

  final String label;
  final Future<void> Function()? onPressed;
  final IconData? icon;
  final ButtonStyle? style;
  final bool outlined;

  @override
  State<ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<ActionButton> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      await widget.onPressed!();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final onPressed = _busy || widget.onPressed == null ? null : _run;
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (_busy) ...[
          SizedBox.square(
            dimension: 17,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: context.c.textMuted),
          ),
          const SizedBox(width: 9),
        ] else if (widget.icon != null) ...[
          Icon(widget.icon, size: 19),
          const SizedBox(width: 8),
        ],
        Flexible(child: Text(widget.label, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ],
    );
    return widget.outlined
        ? OutlinedButton(onPressed: onPressed, style: widget.style, child: child)
        : FilledButton(onPressed: onPressed, style: widget.style, child: child);
  }
}

/// Silme gibi geri alınamayan işlerin kırmızı düğmesi.
ButtonStyle dangerStyle(BuildContext context) => FilledButton.styleFrom(
  backgroundColor: context.c.danger,
  foregroundColor: context.isDark ? context.c.bg : Colors.white,
);

/// Şikâyet sayfası; [target]: `listing`, `user`, `review`, `message`, `question`, `answer`.
Future<void> reportSheet(BuildContext context, WidgetRef ref, {required String target, required String id}) async {
  if (!requireSignIn(context, ref, 'Şikâyet etmek için önce giriş yapmalısın.')) return;
  final reasons = [
    for (final r in ReportReason.values)
      if (target == 'listing' || (r != ReportReason.soldAlready && r != ReportReason.duplicate)) r,
  ];
  final sent = await saveSheet(
    context,
    title: 'Şikâyet et',
    subtitle: 'Ekibimiz inceler; kimin bildirdiği paylaşılmaz',
    submit: 'Gönder',
    fields: [
      FieldSpec('neden', 'Neden', options: [for (final r in reasons) r.label]),
      FieldSpec(
        'aciklama',
        'Açıklama',
        required: false,
        lines: 3,
        hint: 'Ne olduğunu kısaca anlat',
        formatters: [LengthLimitingTextInputFormatter(1000)],
      ),
    ],
    onSave: (v, _) => ref
        .read(engagementRepositoryProvider)
        .report(
          target: target,
          id: id,
          reason: reasons.firstWhere((r) => r.label == v['neden']),
          detail: v['aciklama']!.isEmpty ? null : v['aciklama'],
        ),
  );
  if (sent && context.mounted) showToast(context, 'Şikâyetin alındı. Teşekkürler.');
}

/// Boş sonuç, hata ve giriş çağrısı.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.text,
    required this.icon,
    this.action,
    this.compact = false,
  });

  final String title;
  final String text;
  final IconData icon;
  final Widget? action;

  /// Kart içindeki küçük boş durumlar.
  final bool compact;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: compact ? 14 : 44, horizontal: compact ? 8 : 24),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconBox(icon, size: compact ? 52 : 84, round: true),
          SizedBox(height: compact ? 12 : 20),
          Text(title, textAlign: TextAlign.center, style: compact ? context.tt.title : context.tt.h3),
          const SizedBox(height: 6),
          Text(
            text,
            textAlign: TextAlign.center,
            style: (compact ? context.tt.bodySm : context.tt.body).copyWith(color: context.c.textSecondary),
          ),
          if (action != null) ...[SizedBox(height: compact ? 14 : 20), action!],
        ],
      ),
    ),
  );
}

/// Yüklenirken gösterilen alan.
class LoadingBox extends StatelessWidget {
  const LoadingBox({super.key, this.height = 200});

  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Center(
      child: SizedBox.square(
        dimension: 28,
        child: CircularProgressIndicator(strokeWidth: 3, color: context.c.brandText),
      ),
    ),
  );
}

/// Yüklenen içeriğin yerini tutan gri kutu; [Shimmer] içinde parıldar.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, this.height = 14, this.radius = 8});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(color: context.c.skeletonBase, borderRadius: BorderRadius.circular(radius)),
  );
}

/// Çocuklarındaki [SkeletonBox]'ların üstünden geçen ışık.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _controller.stop() : _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (bounds) => LinearGradient(
          colors: [c.skeletonBase, c.skeletonHighlight, c.skeletonBase],
          stops: const [0.35, 0.5, 0.65],
          transform: _Slide(_controller.value * 3 - 1.5),
        ).createShader(bounds),
        child: child,
      ),
    );
  }
}

class _Slide extends GradientTransform {
  const _Slide(this.shift);

  final double shift;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * shift, 0, 0);
}

/// Satır satır yüklenen listelerin iskeleti (sohbet, bildirim, menü).
class SkeletonRows extends StatelessWidget {
  const SkeletonRows({super.key, this.count = 6});

  final int count;

  @override
  Widget build(BuildContext context) => Shimmer(
    child: Column(
      children: [
        for (var i = 0; i < count; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                const SkeletonBox(width: 48, height: 48, radius: 24),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 9,
                    children: [
                      SkeletonBox(width: 120.0 + 30 * (i % 3)),
                      const SkeletonBox(height: 11),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Hatası ekranda görünmeyen veriler: gelmeyince ilgili bölüm sessizce boş kalır.
final _quiet = <ProviderOrFamily>[
  accountProvider,
  appConfigProvider,
  authOptionsProvider,
  badgesProvider,
  blockedUsersProvider,
  emergenciesProvider,
  escrowsProvider,
  profileStatsProvider,
  savedSearchesProvider,
  ticketsProvider,
  userPrefsProvider,
  verificationsProvider,
];

/// Sunucudan gelen verinin üç hâli: yükleniyor, hata (yeniden dene) ve içerik.
/// Yenileme sırasında eski içerik ekranda kalır.
class AsyncBody<T> extends StatelessWidget {
  const AsyncBody(
    this.value, {
    super.key,
    required this.builder,
    required this.onRetry,
    this.loading,
    this.compact = false,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final VoidCallback onRetry;
  final Widget? loading;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (value.hasValue) return builder(value.value as T);
    if (value.hasError && !value.isLoading) {
      final failure = AppFailure.from(value.error!);
      return EmptyState(
        title: failure is NotFoundFailure ? 'Bulunamadı' : 'Yüklenemedi',
        text: failure.message,
        icon: failure is NotFoundFailure ? AppIcons.search : AppIcons.warning,
        compact: compact,
        action: OutlinedButton(
          onPressed: () {
            // Uygulama bağlantı yokken açıldıysa yalnızca bu bölüm değil, eksik kalanlar da gelsin.
            _quiet.forEach(ProviderScope.containerOf(context, listen: false).invalidate);
            onRetry();
          },
          child: const Text('Yeniden Dene'),
        ),
      );
    }
    return loading ?? LoadingBox(height: compact ? 120 : 220);
  }
}

/// Üyelere özel bölümlerde ziyaretçiye gösterilen giriş çağrısı.
class SignInPanel extends StatelessWidget {
  const SignInPanel({
    super.key,
    required this.title,
    required this.text,
    this.icon = AppIcons.lock,
    this.compact = false,
  });

  final String title;
  final String text;
  final IconData icon;
  final bool compact;

  @override
  Widget build(BuildContext context) => EmptyState(
    title: title,
    text: text,
    icon: icon,
    compact: compact,
    action: Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        FilledButton(onPressed: () => context.push('/giris'), child: const Text('Giriş Yap')),
        OutlinedButton(onPressed: () => context.push('/kayit'), child: const Text('Hesap Oluştur')),
      ],
    ),
  );
}
