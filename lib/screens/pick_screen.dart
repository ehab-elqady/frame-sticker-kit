import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../facebook.dart';
import '../theme.dart';
import 'editor_screen.dart';

class PickScreen extends StatefulWidget {
  const PickScreen({super.key, this.initialLink, this.autoStart = false});
  final String? initialLink;
  final bool autoStart;
  @override
  State<PickScreen> createState() => _PickScreenState();
}

class _PickScreenState extends State<PickScreen> {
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

  Future<void> _open(String path) async {
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EditorScreen(videoPath: path)));
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _fromDevice() async {
    setState(() {
      _reasons = const [];
      _step = '';
    });
    final f = await FilePicker.pickFile(type: FileType.video);
    final p = f?.path;
    if (p != null) await _open(p);
  }

  Future<void> _grab(String raw) async {
    if (raw.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _reasons = const [];
      _step = 'بندوّر على الفيديو';
    });
    final res = await Facebook.resolve(raw);
    if (!mounted) return;
    if (!res.ok) {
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
    final path = await Facebook.download(res.url!, tmp, onProgress: (got, total) {
      if (!mounted) return;
      setState(() => _step = total == null
          ? 'بننزّل ${(got / 1048576).toStringAsFixed(1)} م.ب'
          : 'بننزّل ${(got * 100 / total).toStringAsFixed(0)}٪');
    });
    if (!mounted) return;
    setState(() {
      _busy = false;
      _step = '';
    });
    if (path == null) {
      setState(() {
        _reasons = ['الرابط اتلقى لكن التنزيل نفسه فشل (ممكن يكون مقفول على منطقتك)'];
        _showDirect = true;
      });
      return;
    }
    await _open(path);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: T.ink, elevation: 0, title: const Text('فيديو جديد')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          if (_reasons.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: T.beige,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: T.red, width: 2),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('الرابط مش متاح', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: T.red)),
                  const SizedBox(height: 8),
                  Text('جرّبنا ${_reasons.length} طريقة وكلها فشلت. ده اللي رجع فعلًا:', style: T.body),
                  const SizedBox(height: 8),
                  ..._reasons.map((r) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('• $r',
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(fontSize: 12, height: 1.35, color: T.muted)),
                      )),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          TextField(
            controller: _link,
            textDirection: TextDirection.ltr,
            style: const TextStyle(color: T.beige),
            decoration: InputDecoration(
              labelText: 'لينك الفيديو',
              labelStyle: T.onDarkSmall,
              hintText: 'https://www.facebook.com/watch/?v=...',
              hintStyle: const TextStyle(color: Color(0xFF6B564B)),
              filled: true,
              fillColor: T.ink2,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 12),
          RedButton(_busy ? (_step.isEmpty ? 'بنشتغل' : _step) : 'هات الفيديو من اللينك',
              busy: _busy, onTap: _busy ? null : () => _grab(_link.text)),
          const SizedBox(height: 10),
          SoftButton('اختار فيديو من الجهاز',
              icon: Icons.folder_open, dark: true, onTap: _busy ? null : _fromDevice),
          if (_showDirect) ...[
            const SizedBox(height: 22),
            const Text('أو الصق رابط mp4 مباشر', style: T.onDark),
            const SizedBox(height: 8),
            TextField(
              controller: _direct,
              textDirection: TextDirection.ltr,
              style: const TextStyle(color: T.beige),
              decoration: InputDecoration(
                hintText: 'https://...fbcdn.net/....mp4',
                hintStyle: const TextStyle(color: Color(0xFF6B564B)),
                filled: true,
                fillColor: T.ink2,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 10),
            SoftButton('نزّل الرابط المباشر', dark: true, onTap: _busy ? null : () => _grab(_direct.text)),
          ],
          const SizedBox(height: 18),
          const Text('أسرع وأضمن مسار دايمًا: الفيديو من جهازك.', style: T.onDarkSmall, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
