import 'package:flutter/material.dart';

import '../app_settings.dart';
import '../i18n.dart';
import '../theme.dart';

/// الإعدادات: المظهر (فاتح/غامق/حسب النظام) واللغة (عربي/إنجليزي).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final s = AppSettings.i;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: Text(tr('settings'))),
      body: AnimatedBuilder(
        animation: s,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            _sec(p, tr('appearance')),
            _seg(
              p,
              id: 'mode',
              labels: [tr('light'), tr('dark'), tr('system')],
              selected: switch (s.mode) {
                ThemeMode.light => 0,
                ThemeMode.dark => 1,
                ThemeMode.system => 2,
              },
              onPick: (i) => s.setMode(
                  [ThemeMode.light, ThemeMode.dark, ThemeMode.system][i]),
            ),
            const SizedBox(height: 18),
            _sec(p, tr('language')),
            _seg(
              p,
              id: 'lang',
              labels: ['العربي', 'English'],
              selected: s.isArabic ? 0 : 1,
              onPick: (i) => s.setLang(i == 0 ? 'ar' : 'en'),
            ),
            const SizedBox(height: 18),
            _sec(p, tr('about')),
            _row(p, tr('quality'), tr('high')),
            _row(p, tr('version'), '2.0 (build 12)'),
          ],
        ),
      ),
    );
  }

  Widget _sec(Pal p, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
        child: Text(text,
            style: TextStyle(
                fontSize: 12.5, fontWeight: FontWeight.w800, color: p.muted)),
      );

  Widget _seg(
    Pal p, {
    required String id,
    required List<String> labels,
    required int selected,
    required void Function(int) onPick,
  }) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: p.surface2,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                key: Key('$id-$i'),
                onTap: () => onPick(i),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selected ? p.pill : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: i == selected ? p.onPill : p.text,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _row(Pal p, String label, String value) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 14.5, fontWeight: FontWeight.w700, color: p.text)),
            // القيمة معزولة اتجاهيًا: أرقام/لاتيني جوه نص عربي مش بيتقلب.
            Text('\u2068$value\u2069',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w700, color: p.muted)),
          ],
        ),
      );
}
