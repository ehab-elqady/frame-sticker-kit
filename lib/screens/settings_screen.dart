import 'package:flutter/material.dart';

import '../app_settings.dart';
import '../app_info.dart';
import '../license.dart';
import '../fixed_text.dart';
import '../i18n.dart';
import '../theme.dart';
import 'fixed_text_screen.dart';
import 'info_screen.dart';

/// الإعدادات: المظهر (فاتح/غامق/حسب النظام) واللغة (عربي/إنجليزي).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final s = AppSettings.i;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        // ألوان الشريط من الثيم — الافتراضي كان بيطلع رمادي على رمادي في الغامق.
        backgroundColor: p.bg,
        foregroundColor: p.text,
        title: Text(tr('settings'), style: TextStyle(color: p.text)),
      ),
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
            _sec(p, 'النص الثابت'),
            _fxRow(context, p),
            _sec(p, 'الوصف والحقوق'),
            _infoRow(context, p),
            _sec(p, 'الشعار'),
            _logoSwitch(p),
            _paidSwitch(p),
            const SizedBox(height: 18),
            _sec(p, tr('about')),
            _row(p, tr('quality'), tr('high')),
            _row(p, tr('version'), AppInfo.versionLabel),
          ],
        ),
      ),
    );
  }

  /// صف بيفتح شاشة النص الثابت، وبيوضّح هل هو مفعّل وفيه إيه.
  Widget _fxRow(BuildContext context, Pal p) {
    final fx = FixedText.i;
    return InkWell(
      key: const Key('open-fixed-text'),
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const FixedTextScreen())),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.lineStrong),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('نص على كل ستيكر جديد',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: p.text)),
                  const SizedBox(height: 2),
                  Text(
                    fx.active ? fx.text.trim() : 'مقفول',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: p.muted),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_left, color: p.muted),
          ],
        ),
      ),
    );
  }

  /// الشعار: أيقونة التطبيق + «لقطة» في الركن المقابل للنص الثابت.
  /// صف عادي مش ListTile: الخلفية الملونة على Container بتخفي خلفية الـListTile
  /// وبتفشّل تأكيد Flutter (شوف settings_shots_test).
  /// مفتاح النسخة المدفوعة — محلي وبسيط، من غير أي نظام دفع.
  Widget _paidSwitch(Pal p) {
    // الشاشة Stateless، فبنعيد بناء الصف بس بعد تغيير المفتاح.
    return StatefulBuilder(builder: (context, setLocal) => _paidBox(p, setLocal));
  }

  Widget _paidBox(Pal p, StateSetter setLocal) {
    return Container(
      key: const Key('paid-row'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.lineStrong),
      ),
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('النسخة المدفوعة',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
              const SizedBox(height: 2),
              Text(
                  License.i.paid
                      ? 'مفتوحة: الشعار اختياري.'
                      : 'مقفولة: الشعار بيظهر على كل ستيكر جديد.',
                  style: TextStyle(fontSize: 12.5, height: 1.4, color: p.muted)),
            ],
          ),
        ),
        Switch(
          key: const Key('paid-switch'),
          value: License.i.paid,
          activeThumbColor: p.pill,
          onChanged: (v) => License.i.setPaid(v).then((_) => setLocal(() {})),
        ),
      ]),
    );
  }

  Widget _logoSwitch(Pal p) {
    final info = AppInfo.i;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.lineStrong),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('شعار لقطة على الستيكرات الجديدة',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: p.text)),
                const SizedBox(height: 2),
                Text(
                    License.i.logoForced
                        ? 'صغير في الركن المقابل للنص الثابت. في النسخة المجانية الشعار إجباري.'
                        : 'صغير في الركن المقابل للنص الثابت، وبيزوّد سطر حقوق التطبيق.',
                    style: TextStyle(fontSize: 12.5, height: 1.4, color: p.muted)),
              ],
            ),
          ),
          // بيسمع AppInfo عشان السويتش يتحدّث فورًا من غير خروج ودخول.
          ListenableBuilder(
            listenable: info,
            builder: (_, __) => Switch(
              key: const Key('logo-switch'),
              value: info.logoOn,
              activeThumbColor: p.pill,
              // مجانية ⇒ مقفول على «شغال». مدفوعة ⇒ المستخدم يختار.
              onChanged: License.i.logoForced ? null : (v) => info.setLogoOn(v),
            ),
          ),
        ],
      ),
    );
  }

  /// صف بيفتح شاشة الوصف والحقوق، وبيوضّح اللي مكتوب دلوقتي.
  Widget _infoRow(BuildContext context, Pal p) {
    final info = AppInfo.i;
    final summary = [info.description.trim(), info.rights.trim()]
        .where((e) => e.isNotEmpty)
        .join(' · ');
    return InkWell(
      key: const Key('open-info'),
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const InfoScreen())),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.lineStrong),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('بيتحفظوا مع كل ستيكر جديد',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: p.text)),
                  const SizedBox(height: 2),
                  Text(
                    summary.isEmpty ? 'فاضي' : summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: p.muted),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_left, color: p.muted),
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
