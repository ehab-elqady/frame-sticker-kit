import 'dart:convert';
import 'dart:io';

/// نتيجة محاولة جلب فيديو من لينك فيسبوك.
class FbResult {
  FbResult.ok(this.url, this.attempt)
      : reasons = const [];
  FbResult.fail(this.reasons)
      : url = null,
        attempt = '';

  final String? url;
  final String attempt;
  final List<String> reasons;
  bool get ok => url != null;
}

/// فيسبوك مش بيدّي صفحة الفيديو لطلبات غير المتصفح (watch بترجع 400 للموبايل و302 للديسكتوب)،
/// لكن صفحة الـembed بترجّع HTML فيه روابط الـmp4. فبنجرّب السلسلة دي بالترتيب ونسجّل سبب كل فشل.
class Facebook {
  static const _mobileUa =
      'Mozilla/5.0 (Linux; Android 14; SM-S918B) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36';
  static const _desktopUa =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36';

  static final _patterns = <String>[
    'browser_native_hd_url',
    'browser_native_sd_url',
    'playable_url_quality_hd',
    'playable_url',
    'hd_src',
    'sd_src',
  ];

  static String? videoId(String url) {
    final patterns = <RegExp>[
      RegExp(r'[?&]v=(\d{6,})'),
      RegExp(r'/reel/(\d{6,})'),
      RegExp(r'/videos/(?:[^/]+/)?(\d{6,})'),
      RegExp(r'/video\.php\?[^#]*\bid=(\d{6,})'),
    ];
    for (final p in patterns) {
      final m = p.firstMatch(url);
      if (m != null) return m.group(1);
    }
    return null;
  }

  static bool _isDirectMedia(String url) {
    final u = url.toLowerCase();
    return u.contains('.mp4') || u.contains('fbcdn.net') || u.contains('.m4v');
  }

  static Future<String?> _get(String url, String ua) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set('User-Agent', ua);
      req.headers.set('Accept-Language', 'ar,en;q=0.8');
      req.headers.set('Referer', 'https://www.facebook.com/');
      req.followRedirects = true;
      final res = await req.close();
      if (res.statusCode != 200) return 'HTTP ${res.statusCode}';
      final body = await res.transform(utf8.decoder).join();
      return body;
    } catch (e) {
      return 'ERR $e';
    } finally {
      client.close(force: true);
    }
  }

  static String? _extract(String html) {
    for (final key in _patterns) {
      final m = RegExp('"$key":"([^"]+)"').firstMatch(html);
      if (m == null) continue;
      var u = m.group(1)!;
      u = u.replaceAll(r'\/', '/');
      try {
        u = jsonDecode('"${u.replaceAll('"', r'\"')}"') as String;
      } catch (_) {
        // لو فك الترميز فشل بنكمّل بالرابط زي ما هو.
      }
      if (u.startsWith('http') && u.length > 20) return u;
    }
    return null;
  }

  static Future<FbResult> resolve(String rawUrl) async {
    final url = rawUrl.trim();
    final reasons = <String>[];

    if (_isDirectMedia(url)) {
      return FbResult.ok(url, 'رابط مباشر');
    }

    final id = videoId(url);
    final targets = <MapEntry<String, String>>[
      MapEntry('الصفحة (ديسكتوب)', url),
      if (id != null) MapEntry('embed', 'https://www.facebook.com/video/embed?video_id=$id'),
      if (id != null) MapEntry('mbasic', 'https://mbasic.facebook.com/$id'),
      if (id != null) MapEntry('m.facebook', 'https://m.facebook.com/watch/?v=$id'),
    ];

    for (final t in targets) {
      final body = await _get(t.value, t.key.contains('ديسكتوب') ? _desktopUa : _mobileUa);
      if (body == null) continue;
      if (body.startsWith('HTTP ') || body.startsWith('ERR ')) {
        reasons.add('${t.key}: $body');
        continue;
      }
      final media = _extract(body);
      if (media != null) return FbResult.ok(media, t.key);
      reasons.add('${t.key}: الصفحة رجعت ${body.length} حرف من غير رابط mp4');
    }

    if (id == null) reasons.add('مقدرتش أطلّع رقم الفيديو من اللينك');
    return FbResult.fail(reasons);
  }

  /// تنزيل الملف لمسار مؤقت مع متابعة التحميل.
  static Future<String?> download(String mediaUrl, Directory tmp,
      {void Function(int received, int? total)? onProgress}) async {
    final out = File('${tmp.path}/fb_${DateTime.now().millisecondsSinceEpoch}.mp4');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await client.getUrl(Uri.parse(mediaUrl));
      req.headers.set('User-Agent', _mobileUa);
      req.headers.set('Referer', 'https://www.facebook.com/');
      final res = await req.close();
      if (res.statusCode != 200 && res.statusCode != 206) return null;
      final sink = out.openWrite();
      var got = 0;
      await for (final chunk in res) {
        got += chunk.length;
        sink.add(chunk);
        onProgress?.call(got, res.contentLength > 0 ? res.contentLength : null);
      }
      await sink.close();
      if (!out.existsSync() || out.lengthSync() < 20000) return null;
      return out.path;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
