import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:go_router/go_router.dart';

import '../app/icons.dart';
import 'form_dialog.dart';
import 'ui.dart';

/// Ekranın altında kısa bilgi balonu.
void showToast(BuildContext context, String text, {IconData icon = AppIcons.checkCircle}) {
  final c = context.c;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        width: context.isMobile ? null : 460,
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.surfaceRaised,
        shape: RoundedRectangleBorder(borderRadius: ThRadius.brMd, side: BorderSide(color: c.border)),
        content: Row(
          children: [
            Icon(icon, color: c.brandText, size: 21),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: context.tt.body.copyWith(color: c.text))),
          ],
        ),
      ),
    );
}

/// Giriş ([signUp] ise kayıt) sayfasının yolu; oturum açılınca şu anki sayfaya dönülür.
String signInPath(BuildContext context, {bool signUp = false}) => '/${signUp ? 'kayit' : 'giris'}?donus=${Uri.encodeQueryComponent(GoRouter.of(context).state.uri.toString())}';

/// Oturum açık değilse giriş sayfasına götürür ve false döner.
bool requireSignIn(BuildContext context, WidgetRef ref, [String text = 'Bunun için önce giriş yapmalısın.']) {
  if (ref.read(isSignedInProvider)) return true;
  showToast(context, text, icon: AppIcons.lock);
  context.go(signInPath(context));
  return false;
}

/// Bir kullanıcı eylemini çalıştırır. Hata olursa nedenini gösterip false döner;
/// oturum gerekiyorsa giriş sayfasına götürür.
Future<bool> runAction(BuildContext context, Future<void> Function() action, {String? success}) async {
  try {
    await action();
    if (success != null && context.mounted) showToast(context, success);
    return true;
  } on UnauthorizedFailure catch (e) {
    if (context.mounted) {
      showToast(context, e.message, icon: AppIcons.lock);
      context.go(signInPath(context));
    }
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
  const ActionButton({super.key, required this.label, required this.onPressed, this.icon, this.style, this.outlined = false});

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
          SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2.2, color: context.c.textMuted)),
          const SizedBox(width: 9),
        ] else if (widget.icon != null) ...[
          Icon(widget.icon, size: 18),
          const SizedBox(width: 8),
        ],
        Flexible(child: Text(widget.label, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ],
    );
    return widget.outlined ? OutlinedButton(onPressed: onPressed, style: widget.style, child: child) : FilledButton(onPressed: onPressed, style: widget.style, child: child);
  }
}

/// Geri alınamayan işlerden önce sorulan onay.
Future<bool> confirmDialog(BuildContext context, {required String title, required String text, required String action, IconData icon = AppIcons.warning}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AppDialog(
        title: title,
        icon: icon,
        width: 440,
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(action)),
        ],
        child: Text(text, style: context.tt.body.copyWith(color: context.c.textSecondary)),
      ),
    ) ??
    false;

/// Şikâyet penceresi; [target]: `listing`, `user`, `review`, `message`, `question`, `answer`.
Future<void> reportDialog(BuildContext context, WidgetRef ref, {required String target, required String id}) async {
  if (!requireSignIn(context, ref, 'Şikâyet etmek için önce giriş yapmalısın.')) return;
  final reasons = [
    for (final r in ReportReason.values)
      if (target == 'listing' || (r != ReportReason.soldAlready && r != ReportReason.duplicate)) r,
  ];
  final sent = await saveDialog(
    context,
    title: 'Şikâyet et',
    subtitle: 'Ekibimiz inceler; kimin bildirdiği paylaşılmaz',
    icon: AppIcons.flag,
    submit: 'Gönder',
    fields: [
      FieldSpec('neden', 'Neden', options: [for (final r in reasons) r.label]),
      FieldSpec('aciklama', 'Açıklama', required: false, lines: 3, hint: 'Ne olduğunu kısaca anlat', formatters: [LengthLimitingTextInputFormatter(1000)]),
    ],
    onSave: (v, _) => ref.read(engagementRepositoryProvider).report(target: target, id: id, reason: reasons.firstWhere((r) => r.label == v['neden']), detail: v['aciklama']!.isEmpty ? null : v['aciklama']),
  );
  if (sent && context.mounted) showToast(context, 'Şikâyetin alındı. Teşekkürler.');
}

/// Boş sonuç, hata ve giriş çağrısı kutusu.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, required this.text, required this.icon, this.action, this.compact = false});

  final String title;
  final String text;
  final IconData icon;
  final Widget? action;

  /// Panel içindeki küçük boş durumlar için çerçevesiz hâl.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final size = compact ? 54.0 : 76.0;
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: size, height: size, decoration: BoxDecoration(color: c.brandSoft, shape: BoxShape.circle), child: Icon(icon, size: size * 0.45, color: c.brandText)),
        SizedBox(height: compact ? 12 : 18),
        Text(title, textAlign: TextAlign.center, style: compact ? context.tt.title : context.tt.h3),
        const SizedBox(height: 6),
        Text(text, textAlign: TextAlign.center, style: (compact ? context.tt.bodySm : context.tt.body).copyWith(color: c.textSecondary)),
        if (action != null) ...[SizedBox(height: compact ? 14 : 18), action!],
      ],
    );
    return compact
        ? Padding(padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12), child: Center(child: body))
        : Panel(padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 24), child: Center(child: body));
  }
}

/// Yüklenirken gösterilen alan.
class LoadingBox extends StatelessWidget {
  const LoadingBox({super.key, this.height = 220});

  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: Center(child: SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3, color: context.c.brandText))),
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

/// Backend'den gelen verinin üç hâli: yükleniyor, hata (yeniden dene) ve içerik.
/// Yenileme sırasında eski içerik ekranda kalır.
class AsyncBody<T> extends StatelessWidget {
  const AsyncBody(this.value, {super.key, required this.builder, required this.onRetry, this.loading, this.compact = false});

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
            // Sayfa bağlantı yokken açıldıysa yalnızca bu bölüm değil, eksik kalanlar da gelsin.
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
  const SignInPanel({super.key, required this.title, required this.text, this.compact = false});

  final String title;
  final String text;
  final bool compact;

  @override
  Widget build(BuildContext context) => EmptyState(
        title: title,
        text: text,
        icon: AppIcons.lock,
        compact: compact,
        action: Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton(onPressed: () => context.go(signInPath(context)), child: const Text('Giriş Yap')),
            OutlinedButton(onPressed: () => context.go(signInPath(context, signUp: true)), child: const Text('Hesap Oluştur')),
          ],
        ),
      );
}
