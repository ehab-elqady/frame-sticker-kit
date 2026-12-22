import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../facebook.dart';
import '../theme.dart';
import 'editor_screen.dart';

class PickScreen extends StatefulWidget {
  const PickScreen({super.key});
  @override
  State<PickScreen> createState() => _PickScreenState();
}

class _PickScreenState extends State<PickScreen> {
  final _link = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  Future<void> _open(String path) async {
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EditorScreen(videoPath: path)));
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _fromDevice() async {
    setState(() => _error = null);
    final f = await FilePicker.pickFile(type: FileType.video);
    final p = f?.path;
    if (p != null) await _open(p);
  }

  Future<void> _fromLink() async {
    final url = _link.text.trim();
    if (url.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final tmp = await getTemporaryDirectory();
    final path = await Facebook.resolve(url, tmp);
    if (!mounted) return;
    setState(() => _busy = false);
    if (path == null) {
      setState(() => _error = 'الرابط مش متاح');
      return;
    }
    await _open(path);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: T.ink, elevation: 0, title: const Text('فيديو جديد')),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_error != null) ...[
                      Container(
                        width: double.infinity,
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
                            const SizedBox(height: 6),
                            Text('فيسبوك مش بيسمح بسحب الفيديو من اللينك ده. اختار الفيديو من جهازك وهنكمّل بنفس الخطوات.',
                                style: T.body),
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
                        hintText: 'https://www.facebook.com/...',
                        hintStyle: const TextStyle(color: Color(0xFF6B564B)),
                        filled: true,
                        fillColor: T.ink2,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 12),
                    RedButton('هات الفيديو من اللينك', onTap: _busy ? null : _fromLink, busy: _busy),
                    const SizedBox(height: 12),
                    SoftButton('اختار فيديو من الجهاز', icon: Icons.folder_open, dark: true, onTap: _busy ? null : _fromDevice),
                    const SizedBox(height: 18),
                    const Text('أسرع وأضمن مسار: الفيديو من جهازك.', style: T.onDarkSmall, textAlign: TextAlign.center),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
