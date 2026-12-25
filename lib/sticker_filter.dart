import 'models.dart';

/// بند ٧: فلترة الملصقات بالوصف أو الإيموجي. دالة نقيّة عشان تتست لوحدها.
List<Sticker> filterStickers(List<Sticker> input, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return input;
  return input.where((s) {
    if (s.description.toLowerCase().contains(q)) return true;
    for (final e in s.emojis) {
      if (e.toLowerCase().contains(q)) return true;
    }
    return false;
  }).toList();
}
