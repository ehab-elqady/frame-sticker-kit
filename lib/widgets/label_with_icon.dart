import 'package:flutter/material.dart';

/// بند ١٠: أيقونة + نص كعنصرين منفصلين في Row، مش نص مدموج بإيموجي.
/// الأيقونة بتاخد مكانها في RTL تلقائيًا (Row بيتبع اتجاه الصفحة).
class LabelWithIcon extends StatelessWidget {
  const LabelWithIcon({
    super.key,
    required this.icon,
    required this.label,
    this.iconSize = 20,
    this.gap = 8,
    this.style,
    this.mainAxisAlignment = MainAxisAlignment.center,
  });

  final Widget icon;
  final String label;
  final double iconSize;
  final double gap;
  final TextStyle? style;
  final MainAxisAlignment mainAxisAlignment;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: mainAxisAlignment,
      children: [
        icon,
        SizedBox(width: gap),
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            textAlign: TextAlign.start,
            style: style,
          ),
        ),
      ],
    );
  }
}
