import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/links.dart';

/// تحليل روابط المنصات واختيار أفضل mp4 — من غير شبكة.
void main() {
  test('يوتيوب: كل الصيغ', () {
    expect(LinkParse.parse('https://www.youtube.com/watch?v=dQw4w9WgXcQ').id, 'dQw4w9WgXcQ');
    expect(LinkParse.parse('https://youtu.be/dQw4w9WgXcQ').id, 'dQw4w9WgXcQ');
    expect(LinkParse.parse('https://www.youtube.com/shorts/abc123XYZ_-').id, 'abc123XYZ_-');
    expect(LinkParse.parse('https://www.youtube.com/embed/abc123XYZ_-').id, 'abc123XYZ_-');
    expect(LinkParse.parse('https://youtu.be/').platform, Platform.unknown);
  });

  test('تيك توك', () {
    final t = LinkParse.parse('https://www.tiktok.com/@user/video/7301234567890123456');
    expect(t.platform, Platform.tiktok);
    expect(t.id, '7301234567890123456');
    expect(LinkParse.parse('https://vm.tiktok.com/ZMabc123/').platform, Platform.tiktok);
  });

  test('انستجرام', () {
    final r = LinkParse.parse('https://www.instagram.com/reel/Cx1y2Z3AbCd/?igsh=1');
    expect(r.platform, Platform.instagram);
    expect(r.id, 'Cx1y2Z3AbCd');
    expect(LinkParse.parse('https://www.instagram.com/p/ABC123/').id, 'ABC123');
  });

  test('إكس/تويتر', () {
    final x = LinkParse.parse('https://x.com/someone/status/1734567890123456789?s=20');
    expect(x.platform, Platform.x);
    expect(x.id, '1734567890123456789');
    expect(LinkParse.parse('https://twitter.com/a/status/1734567890123456789').id,
        '1734567890123456789');
  });

  test('فيسبوك ومباشر وغير معروف', () {
    expect(LinkParse.parse('https://www.facebook.com/watch/?v=1234567890').platform,
        Platform.facebook);
    expect(LinkParse.parse('https://cdn.example.com/clip.mp4').platform, Platform.direct);
    expect(LinkParse.parse('https://example.com/page').platform, Platform.unknown);
    expect(LinkParse.parse('').known, isFalse);
  });

  test('اختيار أفضل mp4 من variants بتاعة X', () {
    final variants = [
      {'content_type': 'application/x-mpegURL', 'url': 'https://x/hls.m3u8'},
      {'content_type': 'video/mp4', 'url': 'https://x/low.mp4', 'bitrate': 256000},
      {'content_type': 'video/mp4', 'url': 'https://x/high.mp4', 'bitrate': 2176000},
      {'content_type': 'video/mp4', 'url': 'https://x/mid.mp4', 'bitrate': 832000},
    ];
    expect(LinkParse.bestMp4Variant(variants), 'https://x/high.mp4');
    expect(LinkParse.bestMp4Variant(const []), isNull);
    expect(LinkParse.bestMp4Variant([
      {'content_type': 'application/x-mpegURL', 'url': 'https://x/hls.m3u8'}
    ]), isNull);
  });

  test('اختيار mp4 تدريجي من streamingData بتاعة يوتيوب', () {
    final data = {
      'formats': [
        {'mimeType': 'video/mp4; codecs="avc1"', 'url': 'https://y/360.mp4', 'height': 360},
        {'mimeType': 'video/mp4; codecs="avc1"', 'url': 'https://y/720.mp4', 'height': 720},
        {'mimeType': 'video/webm', 'url': 'https://y/720.webm', 'height': 720},
      ],
      'adaptiveFormats': [
        {'mimeType': 'video/mp4', 'url': 'https://y/1080-nosound.mp4', 'height': 1080},
      ],
    };
    expect(LinkParse.bestProgressiveMp4(data), 'https://y/720.mp4');
    expect(LinkParse.bestProgressiveMp4({'formats': []}), isNull);
  });
}
