import 'package:flutter/material.dart';

import '../app_info.dart';
import '../theme.dart';

/// الوصف والحقوق: نصين بيتكتبوا مرة، وبيتحفظوا مع كل ستيكر جديد وقت إنشائه.
class InfoScreen extends StatefulWidget {
  const InfoScreen({super.key});

  @override
  State<InfoScreen> createState() => _InfoScreenState();
}

class _InfoScreenState extends State<InfoScreen> {
  late final TextEditingController _desc;
  late final TextEditingController _rights;

  @override
  void initState() {
    super.initState();
    _desc = TextEditingController(text: AppInfo.i.description);
    _rights = TextEditingController(text: AppInfo.i.rights);
  }

  @override
  void dispose() {
    _desc.dispose();
    _rights.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final info = AppInfo.i;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        foregroundColor: p.text,
        elevation: 0,
        title: Text('الوصف والحقوق',
            style: TextStyle(color: p.text, fontWeight: FontWeight.w800)),
      ),
      body: AnimatedBuilder(
        animation: info,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Text('بيتحفظوا مع كل ستيكر جديد، وبيظهروا في معلومات الستيكر جوه الحزمة. الستيكرات القديمة مش بتتغير.',
                style: TextStyle(fontSize: 13, height: 1.45, color: p.muted)),
            const SizedBox(height: 16),
            _field(
              p,
              key: const Key('info-description'),
              label: 'الوصف',
              hint: 'مثال: ستيكر من فيديو',
              controller: _desc,
              onChanged: info.setDescription,
            ),
            const SizedBox(height: 14),
            _field(
              p,
              key: const Key('info-rights'),
              label: 'الحقوق',
              hint: 'مثال: الفيديو الأصلي مش ملكي',
              controller: _rights,
              onChanged: info.setRights,
            ),
            if (info.logoOn) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.lineStrong),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('سطر بيتزوّد لوحده مع الشعار',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: p.muted)),
                    const SizedBox(height: 4),
                    Text(AppInfo.appRightsLine,
                        style: TextStyle(fontSize: 13, height: 1.4, color: p.text)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _field(
    Pal p, {
    required Key key,
    required String label,
    required String hint,
    required TextEditingController controller,
    required void Function(String) onChanged,
  }) =>
      TextField(
        key: key,
        controller: controller,
        onChanged: onChanged,
        minLines: 1,
        maxLines: 4,
        style: TextStyle(fontSize: 15, height: 1.45, color: p.text),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          hintStyle: TextStyle(color: p.muted, fontSize: 13),
          labelStyle: TextStyle(color: p.muted),
          filled: true,
          fillColor: p.surface,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: p.lineStrong),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: p.pill, width: 2),
          ),
        ),
      );
}
