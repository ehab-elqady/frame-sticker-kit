import 'dart:convert';
import 'dart:io';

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

class _Page {
  _Page(this.finalUrl, this.body, this.status);
  final Uri finalUrl;
  final String body;
  final int status;
}

/// فيسبوك بيرد 400 على أي طلب ناقص الهيدرز أو جاي من سيرفر.
/// بالهيدرز الكاملة (زي متصفح ديسكتوب) بيرجّع 200 وبيحوّل لينك share/r للينك الريل الحقيقي.
/// صفحة الفيديو نفسها مش بتطلّع روابط mp4، لكن /video/embed?video_id= بتطلّعها.
class Facebook {
  static const _mobileUa =
      'Mozilla/5.0 (Linux; Android 14; SM-S918B) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36';
  static const _desktopUa =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

  static const _keys = <String>[
    'browser_native_hd_url',
    'browser_native_sd_url',
    'playable_url_quality_hd',
    'playable_url',
    'hd_src',
    'sd_src',
  ];

  static String? videoId(String url) {
    final patterns = <RegExp>[
      RegExp(r'/reel/(\d{6,})'),
      RegExp(r'[?&]v=(\d{6,})'),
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

  static Future<Object> _fetch(String url, {bool desktop = true}) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15)
      ..userAgent = desktop ? _desktopUa : _mobileUa;
    try {
      var uri = Uri.parse(url);
      for (var hop = 0; hop < 5; hop++) {
        final req = await client.getUrl(uri);
        req.followRedirects = false;
        req.headers.set('User-Agent', desktop ? _desktopUa : _mobileUa);
        req.headers.set('Accept', 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8');
        req.headers.set('Accept-Language', 'ar,en-US;q=0.9,en;q=0.8');
        req.headers.set('Sec-Fetch-Dest', 'document');
        req.headers.set('Sec-Fetch-Mode', 'navigate');
        req.headers.set('Sec-Fetch-Site', 'none');
        req.headers.set('Upgrade-Insecure-Requests', '1');
        req.headers.set('Referer', 'https://www.facebook.com/');
        final res = await req.close();
        if (res.statusCode >= 300 && res.statusCode < 400) {
          final loc = res.headers.value('location');
          if (loc == null) return 'HTTP ${res.statusCode} بدون Location';
          uri = uri.resolve(loc);
          await res.drain<void>();
          continue;
        }
        if (res.statusCode != 200) return 'HTTP ${res.statusCode} على ${uri.path}';
        final body = await res.transform(utf8.decoder).join();
        return _Page(uri, body, res.statusCode);
      }
      return 'تحويلات كتير على ${Uri.parse(url).path}';
    } catch (e) {
      return 'ERR ${e.runtimeType}';
    } finally {
      client.close(force: true);
    }
  }

  static String? _extract(String html) {
    for (final key in _keys) {
      final m = RegExp('"$key":"([^"]+)"').firstMatch(html);
      if (m == null) continue;
      final u = m.group(1)!.replaceAll(r'\/', '/').replaceAll(r'\u0025', '%');
      if (u.startsWith('http') && u.length > 20) return u;
    }
    return null;
  }

  static Future<FbResult> resolve(String rawUrl) async {
    final input = rawUrl.trim();
    final reasons = <String>[];

    if (_isDirectMedia(input)) return FbResult.ok(input, 'رابط مباشر');

    var id = videoId(input);

    // (١) افتح اللينك زي متصفح حقيقي وامشي ورا التحويلات — ده اللي بيحوّل share/r لريل.
    final first = await _fetch(input);
    if (first is _Page) {
      final media = _extract(first.body);
      if (media != null) return FbResult.ok(media, 'الصفحة');
      final resolved = videoId(first.finalUrl.toString());
      if (resolved != null) id = resolved;
      reasons.add('الصفحة: رجعت ${first.body.length} حرف من غير رابط mp4'
          '${id != null ? ' (رقم الفيديو $id)' : ''}');
    } else {
      reasons.add('الصفحة: $first');
    }

    if (id == null) {
      reasons.add('مقدرتش أطلّع رقم الفيديو من اللينك');
      return FbResult.fail(reasons);
    }

    // (٢) صفحة الـembed بترجّع روابط mp4 مباشرة.
    final embed = await _fetch('https://www.facebook.com/video/embed?video_id=$id', desktop: false);
    if (embed is _Page) {
      final media = _extract(embed.body);
      if (media != null) return FbResult.ok(media, 'embed');
      reasons.add('embed: مفيش رابط mp4 في الصفحة');
    } else {
      reasons.add('embed: $embed');
    }

    // (٣) نسخ الموبايل — بتطلب تسجيل دخول غالبًا.
    for (final alt in ['https://mbasic.facebook.com/$id', 'https://m.facebook.com/watch/?v=$id']) {
      final r = await _fetch(alt, desktop: false);
      if (r is _Page) {
        final media = _extract(r.body);
        if (media != null) return FbResult.ok(media, 'موبايل');
        reasons.add('${Uri.parse(alt).host}: مفيش رابط mp4');
      } else {
        reasons.add('${Uri.parse(alt).host}: $r');
      }
    }

    return FbResult.fail(reasons);
  }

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
