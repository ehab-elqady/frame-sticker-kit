/// تحليل روابط المنصات واختيار أفضل مصدر mp4 — الجزء النقي القابل للاختبار
/// (من غير شبكة). التنزيل نفسه مسؤولية الطبقة اللي فوق.
library;

enum Platform { youtube, tiktok, instagram, x, facebook, direct, unknown }

class LinkTarget {
  const LinkTarget(this.platform, this.id, {this.url = ''});
  final Platform platform;
  final String id;
  final String url;

  bool get known => platform != Platform.unknown;
}

class LinkParse {
  /// بيفهم كل صيغ اللينك الشائعة لكل منصة.
  static LinkTarget parse(String raw) {
    final url = raw.trim();
    if (url.isEmpty) return const LinkTarget(Platform.unknown, '');
    final u = Uri.tryParse(url);
    final host = (u?.host ?? '').toLowerCase();
    final path = u?.path ?? '';

    if (url.toLowerCase().contains('.mp4')) {
      return LinkTarget(Platform.direct, url, url: url);
    }
    if (host.endsWith('youtube.com') ||
        host == 'youtu.be' ||
        host.endsWith('youtube-nocookie.com')) {
      final id = _youtubeId(host, path, u);
      return LinkTarget(id == null ? Platform.unknown : Platform.youtube, id ?? '', url: url);
    }
    if (host.endsWith('tiktok.com') || host == 'vm.tiktok.com' || host == 'vt.tiktok.com') {
      final m = RegExp(r'/video/(\d{6,})').firstMatch(path) ??
          RegExp(r'/v/(\d{6,})').firstMatch(path);
      return LinkTarget(Platform.tiktok, m?.group(1) ?? '', url: url);
    }
    if (host.endsWith('instagram.com')) {
      final m = RegExp(r'/(reel|reels|p|tv)/([A-Za-z0-9_-]+)').firstMatch(path);
      return LinkTarget(
          m == null ? Platform.unknown : Platform.instagram, m?.group(2) ?? '', url: url);
    }
    if (host == 'x.com' || host.endsWith('twitter.com') || host == 't.co') {
      final m = RegExp(r'/status(?:es)?/(\d{6,})').firstMatch(path);
      return LinkTarget(m == null ? Platform.unknown : Platform.x, m?.group(1) ?? '', url: url);
    }
    if (host.endsWith('facebook.com') || host == 'fb.watch' || host.endsWith('fb.com')) {
      return LinkTarget(Platform.facebook, '', url: url);
    }
    return LinkTarget(Platform.unknown, '', url: url);
  }

  static String? _youtubeId(String host, String path, Uri? u) {
    if (host == 'youtu.be') {
      final seg = path.replaceFirst('/', '');
      return seg.isEmpty ? null : seg;
    }
    final v = u?.queryParameters['v'];
    if (v != null && v.isNotEmpty) return v;
    final m = RegExp(r'/(shorts|embed|live|v)/([A-Za-z0-9_-]{6,})').firstMatch(path);
    return m?.group(2);
  }

  /// من variants بتاعة تويتر/X: أعلى bitrate mp4 (من غير HLS).
  static String? bestMp4Variant(List<dynamic> variants) {
    String? best;
    var bestRate = -1;
    for (final v in variants) {
      if (v is! Map) continue;
      final type = (v['content_type'] ?? v['content-type'] ?? '').toString();
      final src = (v['url'] ?? '').toString();
      if (src.isEmpty) continue;
      if (!type.contains('mp4') && !src.contains('.mp4')) continue;
      final rate = int.tryParse('${v['bitrate'] ?? 0}') ?? 0;
      if (rate >= bestRate) {
        bestRate = rate;
        best = src;
      }
    }
    return best;
  }

  /// من streamingData بتاعة يوتيوب: mp4 تدريجي (صوت وصورة مع بعض) بأعلى دقة.
  static String? bestProgressiveMp4(Map<String, dynamic> streamingData) {
    final formats = (streamingData['formats'] as List?) ?? const [];
    String? best;
    var bestHeight = -1;
    for (final f in formats) {
      if (f is! Map) continue;
      final mime = (f['mimeType'] ?? '').toString();
      final url = (f['url'] ?? '').toString();
      if (url.isEmpty || !mime.contains('mp4')) continue;
      final h = int.tryParse('${f['height'] ?? 0}') ?? 0;
      if (h >= bestHeight) {
        bestHeight = h;
        best = url;
      }
    }
    return best;
  }
}
