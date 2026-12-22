import 'dart:convert';
import 'dart:io';

/// محاولة best-effort لسحب فيديو من لينك فيسبوك.
/// فيسبوك بيقفل معظم اللينكات، ولو مقفولة بنرجّع null وبنقول للمستخدم يختار من الجهاز.
class Facebook {
  static Future<String?> resolve(String url, Directory tmp) async {
    try {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set('User-Agent',
          'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124 Mobile Safari/537.36');
      req.headers.set('Accept-Language', 'ar,en;q=0.8');
      final res = await req.close();
      if (res.statusCode != 200) return null;
      final body = await res.transform(utf8.decoder).join();
      client.close();

      final patterns = [
        RegExp(r'"sd_src":"([^"]+)"'),
        RegExp(r'"playable_url":"([^"]+)"'),
        RegExp(r'<meta property="og:video" content="([^"]+)"'),
        RegExp(r'"browser_native_hd_url":"([^"]+)"'),
      ];
      String? media;
      for (final p in patterns) {
        final m = p.firstMatch(body);
        if (m != null) {
          media = m.group(1)!.replaceAll(r'\/', '/').replaceAll(r'\u0025', '%');
          break;
        }
      }
      if (media == null) return null;

      final out = File('${tmp.path}/fb_${DateTime.now().millisecondsSinceEpoch}.mp4');
      final dl = HttpClient()..connectionTimeout = const Duration(seconds: 20);
      final r2 = await (await dl.getUrl(Uri.parse(media))).close();
      if (r2.statusCode != 200) return null;
      final sink = out.openWrite();
      await r2.pipe(sink);
      await sink.close();
      dl.close();
      if (!out.existsSync() || out.lengthSync() < 20000) return null;
      return out.path;
    } catch (_) {
      return null;
    }
  }
}
