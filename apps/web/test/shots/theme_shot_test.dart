import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:th_testing/th_testing.dart';

void main() {
  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets('tema önizleme — ${mode.name}', (tester) async {
      await capture(
        tester,
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThTheme.light(),
          darkTheme: ThTheme.dark(),
          themeMode: mode,
          home: const _ThemePreview(),
        ),
        name: 'theme_${mode.name}',
        size: ShotSize.desktop,
      );
    });
  }
}

class _ThemePreview extends StatelessWidget {
  const _ThemePreview();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.tt;
    Widget swatch(String name, Color color) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 84,
            height: 52,
            decoration: BoxDecoration(
              color: color,
              borderRadius: ThRadius.brSm,
              border: Border.all(color: c.border),
            ),
          ),
          const SizedBox(height: 6),
          Text(name, style: t.caption),
        ],
      );
    }

    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(40),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const TarimLogo(height: 44),
                  const SizedBox(height: 28),
                  Text('TASARIM SİSTEMİ', style: t.overline),
                  const SizedBox(height: 8),
                  Text('Hayvancılık ve Tarımın\nDijital Buluşma Noktası',
                      style: t.display),
                  const SizedBox(height: 16),
                  Text(
                    'Üreticiyi, alıcıyı, çobanı, veterineri ve nakliyeciyi tek çatı altında buluşturan yeni nesil tarım-ticaret platformu.',
                    style: t.bodyLg,
                  ),
                  const SizedBox(height: 24),
                  Text('Satılık Simental Düve', style: t.h2),
                  Text('125.000 TL', style: t.priceLg),
                  const SizedBox(height: 8),
                  Text('2 yaşında • 450 kg • Erzurum / Oltu • 12 km',
                      style: t.caption),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      FilledButton(
                          onPressed: () {}, child: const Text('Mesaj Gönder')),
                      const SizedBox(width: 12),
                      OutlinedButton(onPressed: () {}, child: const Text('Ara')),
                      const SizedBox(width: 12),
                      TextButton(
                          onPressed: () {}, child: const Text('Tümünü Gör')),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 48),
            SizedBox(
              width: 520,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      swatch('bg', c.bg),
                      swatch('surface', c.surface),
                      swatch('fill', c.fill),
                      swatch('border', c.border),
                      swatch('brand', c.brand),
                      swatch('brandSoft', c.brandSoft),
                      swatch('gold', c.gold),
                      swatch('goldSoft', c.goldSoft),
                      swatch('sky', c.sky),
                      swatch('danger', c.danger),
                      swatch('warning', c.warning),
                      swatch('bgDeep', c.bgDeep),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: ThRadius.brMd,
                      border: Border.all(color: c.border),
                      boxShadow: c.shadowMd,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Kart başlığı', style: t.title),
                        const SizedBox(height: 6),
                        Text('Gövde metni ğüşıöç ĞÜŞİÖÇ 0123456789',
                            style: t.body),
                        const SizedBox(height: 14),
                        const TextField(
                          decoration: InputDecoration(
                            hintText: 'İlan, ürün, hizmet veya kategori ara...',
                            prefixIcon: Icon(Icons.search_rounded),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Checkbox(value: true, onChanged: (_) {}),
                            Text('Onaylı satıcı', style: t.bodySm),
                            const SizedBox(width: 16),
                            Switch(value: true, onChanged: (_) {}),
                            const SizedBox(width: 16),
                            const Chip(label: Text('Büyükbaş')),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
