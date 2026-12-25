import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../download_log.dart';
import '../media_cache.dart';
import '../facebook.dart';
import '../i18n.dart';
import '../theme.dart';
import 'editor_screen.dart';

/// شاشة الإنشاء: عنوان + رسمة ٣ ستيكرات + زر «اختيار من المعرض» + ٣ مسارات.
/// اللينك مسار من التلاتة (شيت سفلي)، مش خانة ظاهرة فوق.
class PickScreen extends StatelessWidget {
  const PickScreen({super.key, this.initialLink, this.autoStart = false});
  final String? initialLink;
  final bool autoStart;

  static bool _looksLikeImage(String path) =>
      RegExp(r'\.(jpe?g|png|webp|heic|heif|gif|bmp)$', caseSensitive: false).hasMatch(path);

  Future<void> _open(BuildContext context, String path) async {
    final nav = Navigator.of(context);
    if (_looksLikeImage(path)) {
      await nav.push(MaterialPageRoute(builder: (_) => EditorScreen(imagePath: path)));
    } else {
      await nav.push(MaterialPageRoute(builder: (_) => EditorScreen(videoPath: path)));
    }
    if (nav.canPop()) nav.pop();
  }

  Future<void> _fromDevice(BuildContext context) async {
    final f = await FilePicker.pickFile(type: FileType.media);
    final p = f?.path;
    if (p == null || !context.mounted) return;
    await _open(context, p);
  }

  void _linkSheet(BuildContext context, {bool whatsapp = false}) {
    final p = Pal.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.bg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(sheetCtx).viewInsets.bottom),
        child: LinkPanel(
          title: whatsapp ? 'ستيكر من واتساب' : 'لينك فيديو',
          sub: whatsapp
              ? 'الصق لينك الفيديو من واتساب وهنجيبه ونجهّزه للقص.'
              : 'الصق رابط الفيديو وهنجيبه ونجهّزه للقص.',
          initialLink: initialLink,
          autoStart: autoStart,
          onOpen: (path) async {
            Navigator.of(sheetCtx).pop();
            await _open(context, path);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: IconButton(
                  key: const Key('pick-back'),
                  icon: Icon(rtl ? Icons.arrow_forward_ios : Icons.arrow_back_ios, size: 20),
                  color: p.text,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
              // بدون `height` مضغوط: 1.1 كان بيقص أعلى الحروف العربية
              // (الهمزة والشدّة) لأن ارتفاع السطر أقل من ارتفاع الحرف،
              // وTextOverflow.clip الافتراضي بيقطع الزيادة. ارتفاع الخط
              // الطبيعي (Cairo ≈ 1.36) بيسع الحروف كلها.
              Text(tr('create'),
                  textAlign: TextAlign.start,
                  style: TextStyle(
                      fontSize: 34, fontWeight: FontWeight.w800, color: p.text)),
              const SizedBox(height: 6),
              Text(tr('create_sub'),
                  textAlign: TextAlign.start,
                  style: TextStyle(fontSize: 14, height: 1.35, color: p.muted)),
              // الرسمة أقرب للأزرار من النص، زي التصميم.
              const Expanded(
                child: Align(alignment: Alignment(0, 0.42), child: StickerArt()),
              ),
              SizedBox(
                height: 56,
                child: FilledButton(
                  key: const Key('pick-gallery'),
                  onPressed: () => _fromDevice(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.pill,
                    foregroundColor: p.onPill,
                    shape: const StadiumBorder(),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.image, size: 21),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(tr('gallery'),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: PickTile(
                    icon: Icons.content_cut,
                    label: tr('no_background'),
                    onTap: () => _fromDevice(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PickTile(
                    icon: Icons.chat_bubble,
                    label: tr('whatsapp'),
                    onTap: () => _linkSheet(context, whatsapp: true),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PickTile(
                    icon: Icons.link,
                    label: tr('link'),
                    onTap: () => _linkSheet(context),
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// مربع مسار تحت الزر الأساسي.
class PickTile extends StatelessWidget {
  const PickTile({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: SizedBox(
          height: 96,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 26, color: p.text),
            const SizedBox(height: 9),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.text)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// رسمة ٣ ستيكرات متراكبة — مرسومة بالكود، مفيش صورة خارجية.
class StickerArt extends StatelessWidget {
  const StickerArt({super.key});

  @override
  Widget build(BuildContext context) {
    final stroke = Pal.of(context).bg; // حافة بلون الخلفية — نفس التصميم
    // التصميم: الأزرق قدام وهو الأكبر، الزهري وراه، والأصفر ورا خالص على اليمين.
    return SizedBox(
      width: 350,
      height: 250,
      child: Stack(alignment: Alignment.center, children: [
        Transform.translate(
          offset: const Offset(78, 16),
          child: Transform.rotate(
              angle: 0.13, child: FaceCard(const Color(0xFFFFD84D), 104, stroke)),
        ),
        Transform.translate(
          offset: const Offset(14, -2),
          child: Transform.rotate(
              angle: 0.02, child: FaceCard(const Color(0xFFFF9CBC), 118, stroke)),
        ),
        Transform.translate(
          offset: const Offset(-64, 8),
          child: Transform.rotate(
              angle: -0.15, child: FaceCard(const Color(0xFF7FB2FF), 132, stroke)),
        ),
      ]),
    );
  }
}

class FaceCard extends StatelessWidget {
  const FaceCard(this.color, this.side, this.stroke, {super.key});
  final Color color;
  final double side;
  final Color stroke;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: side,
      height: side,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(side * 0.26),
        border: Border.all(color: stroke, width: 5),
        boxShadow: const [
          BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 8)),
        ],
      ),
      child: CustomPaint(painter: _FacePainter(side)),
    );
  }
}

class _FacePainter extends CustomPainter {
  const _FacePainter(this.side);
  final double side;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()..color = const Color(0xFF111214);
    final eye = side * 0.055;
    for (final x in [0.33, 0.67]) {
      canvas.drawCircle(Offset(size.width * x, size.height * 0.41), eye, ink);
    }
    final smile = Paint()
      ..color = const Color(0xFF111214)
      ..style = PaintingStyle.stroke
      ..strokeWidth = side * 0.045
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCenter(
          center: Offset(size.width * 0.5, size.height * 0.55),
          width: side * 0.36,
          height: side * 0.28),
      0.35,
      2.44,
      false,
      smile,
    );
  }

  @override
  bool shouldRepaint(covariant _FacePainter old) => old.side != side;
}

/// مسار اللينك: خانة + تنزيل + أسباب الفشل. بيتفتح من مربع «لينك».
class LinkPanel extends StatefulWidget {
  const LinkPanel(
      {super.key,
      this.title = 'لينك فيديو',
      this.sub = 'الصق رابط الفيديو وهنجيبه ونجهّزه للقص.',
      this.initialLink,
      this.autoStart = false,
      required this.onOpen});
  final String title;
  final String sub;
  final String? initialLink;
  final bool autoStart;
  final Future<void> Function(String path) onOpen;

  @override
  State<LinkPanel> createState() => _LinkPanelState();
}

class _LinkPanelState extends State<LinkPanel> {
  final _link = TextEditingController();
  final _direct = TextEditingController();
  bool _busy = false;
  String _step = '';
  List<String> _reasons = const [];
  bool _showDirect = false;

  @override
  void initState() {
    super.initState();
    final l = widget.initialLink;
    if (l != null) {
      _link.text = l;
      if (widget.autoStart) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _grab(l));
      }
    }
  }

  @override
  void dispose() {
    _link.dispose();
    _direct.dispose();
    super.dispose();
  }

  Future<void> _grab(String raw) async {
    if (raw.trim().isEmpty) return;
    // كل محاولة تنزيل بتتسجل — مكتملة أو فاشلة أو متوقفة.
    final logId = DownloadLog.i.start(raw);
    setState(() {
      _busy = true;
      _reasons = const [];
      _step = 'بندوّر على الفيديو';
    });
    // بند ١١: نفس الرابط اتنزّل قبل كده؟ بنفتحه من الكاش على طول.
    final cached = MediaCache.i.lookup(raw);
    if (cached != null) {
      DownloadLog.i.finish(logId, DownloadStatus.complete,
          reason: 'من الكاش', path: cached.path);
      setState(() {
        _busy = false;
        _step = '';
      });
      await widget.onOpen(cached.path);
      return;
    }
    final res = await Facebook.resolve(raw);
    if (!mounted) return;
    if (!res.ok) {
      DownloadLog.i.finish(logId, DownloadStatus.failed,
          reason: res.reasons.isEmpty ? 'الرابط مالقاش فيديو' : res.reasons.join(' · '));
      setState(() {
        _busy = false;
        _step = '';
        _reasons = res.reasons;
        _showDirect = true;
      });
      return;
    }
    setState(() => _step = 'بننزّل الفيديو (${res.attempt})');
    final tmp = await getTemporaryDirectory();
    String? path;
    try {
      path = await Facebook.download(res.url!, tmp, onProgress: (got, total) {
        if (!mounted) return;
        setState(() => _step = total == null
            ? 'بننزّل ${(got / 1048576).toStringAsFixed(1)} م.ب'
            : 'بننزّل ${(got * 100 / total).toStringAsFixed(0)}٪');
      });
    } catch (e) {
      DownloadLog.i.finish(logId, DownloadStatus.failed, reason: 'التنزيل وقف: $e');
      rethrow;
    }
    if (!mounted) {
      DownloadLog.i.finish(logId, DownloadStatus.stopped,
          reason: 'الشاشة اتقفلت قبل ما التنزيل يخلص');
      return;
    }
    setState(() {
      _busy = false;
      _step = '';
    });
    if (path == null) {
      DownloadLog.i.finish(logId, DownloadStatus.failed,
          reason: 'الرابط اتلقى لكن التنزيل نفسه فشل');
      setState(() {
        _reasons = ['الرابط اتلقى لكن التنزيل نفسه فشل (ممكن يكون مقفول على منطقتك)'];
        _showDirect = true;
      });
      return;
    }
    // بنحفظ نسخة في الكاش بمفتاح الرابط، وبنطبّق الحد الأقصى فورًا،
    // وبنسجّل مسار الملف في السطر عشان الفتح السريع بعد كده.
    final put = await MediaCache.i.put(raw, File(path));
    DownloadLog.i.finish(logId, DownloadStatus.complete,
        path: (put ?? File(path)).path);
    MediaCache.i.purge();
    await widget.onOpen(path);
  }

  InputDecoration _dec(Pal p, String hint) => InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: p.muted, fontSize: 13),
        filled: true,
        fillColor: p.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      );

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: p.line, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            Text(widget.title,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.text)),
            const SizedBox(height: 6),
            Text(widget.sub, style: TextStyle(fontSize: 13, height: 1.4, color: p.muted)),
            const SizedBox(height: 14),
            TextField(
              key: const Key('pick-link-field'),
              controller: _link,
              textDirection: TextDirection.ltr,
              style: TextStyle(color: p.text),
              decoration: _dec(p, 'https://www.facebook.com/watch/?v=...'),
            ),
            const SizedBox(height: 12),
            AccentButton(_busy ? (_step.isEmpty ? 'بنشتغل' : _step) : 'هات الفيديو من اللينك',
                busy: _busy, onTap: _busy ? null : () => _grab(_link.text)),
            if (_reasons.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: p.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الرابط مش متاح',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800, color: p.text)),
                    const SizedBox(height: 6),
                    Text('جرّبنا ${_reasons.length} طريقة وكلها فشلت:',
                        style: TextStyle(fontSize: 12.5, color: p.muted)),
                    const SizedBox(height: 6),
                    ..._reasons.map((r) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text('• $r',
                              textDirection: TextDirection.ltr,
                              style: TextStyle(fontSize: 11.5, height: 1.35, color: p.muted)),
                        )),
                  ],
                ),
              ),
            ],
            if (_showDirect) ...[
              const SizedBox(height: 16),
              Text('أو الصق رابط mp4 مباشر',
                  style: TextStyle(fontSize: 13, color: p.muted)),
              const SizedBox(height: 8),
              TextField(
                controller: _direct,
                textDirection: TextDirection.ltr,
                style: TextStyle(color: p.text),
                decoration: _dec(p, 'https://...fbcdn.net/....mp4'),
              ),
              const SizedBox(height: 10),
              SoftButton('نزّل الرابط المباشر',
                  icon: Icons.download, onTap: _busy ? null : () => _grab(_direct.text)),
            ],
          ],
        ),
      ),
    );
  }
}
