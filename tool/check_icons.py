#!/usr/bin/env python3
"""بند: كل أيقونة في lib/ لازم يكون ليها جليف في الخط اللي التطبيق بيبنيه فعلًا.
أي واحدة ناقصة = مربع فاضي على الشاشة.
الاستخدام: python3 tool/check_icons.py   (بعد flutter build web --release)
"""
import re
import sys
import pathlib
from fontTools.ttLib import TTFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
SDK_ICONS = pathlib.Path('/home/sandbox/sdk/flutter/packages/flutter/lib/src/material/icons.dart')
BUILT_MATERIAL = ROOT / 'build/web/assets/fonts/MaterialIcons-Regular.otf'
FA_DIR = ROOT / 'build/web/assets/packages/font_awesome_flutter/lib/fonts'
FA_SOLID = FA_DIR / 'Font-Awesome-7-Free-Solid-900.otf'


def cmap_of(path):
    return set(TTFont(str(path)).getBestCmap().keys())


def main():
    # التعريفات ممكن تكون متعدّدة السطور، فبنسمح بمسافات/أسطر جديدة.
    codes = dict(re.findall(
        r'static const IconData ([a-zA-Z0-9_]+)\s*=\s*IconData\(\s*(0x[0-9a-fA-F]+)',
        SDK_ICONS.read_text(), re.S))
    mat = cmap_of(BUILT_MATERIAL)
    fa = cmap_of(FA_SOLID)

    mat_used, fa_used = set(), set()
    for p in (ROOT / 'lib').rglob('*.dart'):
        t = p.read_text()
        mat_used |= set(re.findall(r'(?<!FontAwesome)Icons\.([a-zA-Z0-9_]+)', t))
        fa_used |= set(re.findall(r'FontAwesomeIcons\.([a-zA-Z0-9_]+)', t))

    missing = []
    for n in sorted(mat_used):
        cp = codes.get(n)
        if cp is None or int(cp, 16) not in mat:
            missing.append(f'Material: {n} ({cp})')
    print(f'Material icons used: {len(mat_used)} · glyphs in built font: {len(mat)}')
    print(f'Font Awesome icons used: {len(fa_used)} (solid font glyphs: {len(fa)})')
    if missing:
        print('MISSING:', len(missing))
        for m in missing:
            print('  -', m)
        return 1
    print('MISSING: 0 — كل أيقونة مستخدمة ليها جليف')
    return 0


if __name__ == '__main__':
    sys.exit(main())
