import 'package:flutter/material.dart';

import '../i18n.dart';
import '../text_overlay.dart';
import '../theme.dart';

/// لوحة النص في المحرر: لحد ٣ نصوص، لكل واحد لون وحجم وحدود سودا.
class TextPanel extends StatelessWidget {
  const TextPanel({
    super.key,
    required this.texts,
    required this.selected,
    required this.controller,
    required this.onAdd,
    required this.onSelect,
    required this.onUpdate,
    required this.onRemove,
  });

  final List<StickerText> texts;
  final int selected;
  final TextEditingController controller;
  final VoidCallback onAdd;
  final void Function(int index) onSelect;
  final void Function(StickerText updated) onUpdate;
  final void Function(int index) onRemove;

  static const List<Color> palette = [
    Color(0xFFFFD84D),
    Color(0xFFFFFFFF),
    Color(0xFF111111),
    Color(0xFFFF3B30),
    Color(0xFF34C759),
    Color(0xFF3B82F6),
  ];

  bool get _hasSel => selected >= 0 && selected < texts.length;

  @override
  Widget build(BuildContext context) {
    final t = _hasSel ? texts[selected] : null;
    final p = Pal.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(
              child: Text(tr('text_on_sticker'),
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.text))),
          Text('${texts.length}/${StickerText.maxCount}',
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w800, color: p.muted)),
        ]),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < texts.length; i++)
              InkWell(
                key: Key('text-chip-$i'),
                onTap: () => onSelect(i),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: selected == i ? p.pill : p.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                        color: selected == i ? p.pill : Colors.transparent, width: 1.5),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration:
                          BoxDecoration(color: texts[i].color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      texts[i].text.trim().isEmpty ? '${tr('text_n')} ${i + 1}' : texts[i].text,
                      style: TextStyle(
                          color: selected == i ? p.onPill : p.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w700),
                    ),
                  ]),
                ),
              ),
            if (texts.length < StickerText.maxCount)
              InkWell(
                key: const Key('add-text'),
                onTap: onAdd,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: p.line, width: 1.5),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.add, color: p.text, size: 16),
                    const SizedBox(width: 4),
                    Text(tr('add_text'),
                        style: TextStyle(
                            color: p.text, fontSize: 13, fontWeight: FontWeight.w800)),
                  ]),
                ),
              ),
          ],
        ),
        if (t != null) ...[
          const SizedBox(height: 8),
          TextField(
            key: const Key('text-field'),
            controller: controller,
            maxLength: 40,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            decoration: InputDecoration(
              hintText: tr('text_placeholder'),
              counterText: '',
              isDense: true,
              filled: true,
              fillColor: p.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onChanged: (v) => onUpdate(t.copyWith(text: v)),
          ),
          const SizedBox(height: 8),
          Row(children: [
            for (var i = 0; i < palette.length; i++)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: InkWell(
                  key: Key('color-$i'),
                  onTap: () => onUpdate(t.copyWith(color: palette[i])),
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: palette[i],
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: t.color == palette[i] ? p.text : p.line,
                        width: t.color == palette[i] ? 3 : 1,
                      ),
                    ),
                  ),
                ),
              ),
            const Spacer(),
            InkWell(
              key: const Key('text-outline'),
              onTap: () => onUpdate(t.copyWith(outline: !t.outline)),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: t.outline ? p.pill : p.surface,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(tr('outline'),
                    style: TextStyle(
                        color: t.outline ? p.onPill : p.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
          Row(children: [
            Text(tr('size'), style: TextStyle(fontSize: 13, color: p.muted)),
            Expanded(
              child: Slider(
                key: const Key('text-size'),
                value: t.size.clamp(0.05, 0.45),
                min: 0.05,
                max: 0.45,
                onChanged: (v) => onUpdate(t.copyWith(size: v)),
              ),
            ),
            Text('${(t.size * 100).round()}%',
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800, color: p.text)),
            const SizedBox(width: 8),
            InkWell(
              key: const Key('text-delete'),
              onTap: () => onRemove(selected),
              child: Icon(Icons.delete_outline, color: p.muted, size: 20),
            ),
          ]),
        ],
      ],
    );
  }
}
