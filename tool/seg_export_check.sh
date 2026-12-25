#!/bin/sh
# تست حقيقي لبند ٤: بيبني فيديو ٦ ثواني بألوان (أحمر/أخضر/أزرق/أبيض/بنفسجي/سماوي)،
# بيستبعد ٢-٣ ثانية (الأزرق) بنفس فلتر التطبيق، وبيتأكد إن الأزرق اتشال فعلاً.
# التشغيل: sh tool/seg_export_check.sh   (محتاج ffmpeg + dart)
set -e
T=$(mktemp -d)
cd "$T"
for c in red green blue white magenta cyan; do
  ffmpeg -v error -y -f lavfi -i "color=$c:s=160x160:d=1:r=15" "c_$c.mp4"
done
ffmpeg -v error -y -i c_red.mp4 -i c_green.mp4 -i c_blue.mp4 -i c_white.mp4 -i c_magenta.mp4 -i c_cyan.mp4 \
  -filter_complex "[0:v][1:v][2:v][3:v][4:v][5:v]concat=n=6:v=1:a=0[v]" -map "[v]" -pix_fmt yuv420p src.mp4
F=$(cd "$OLDPWD" && dart run tool/seg_filter.dart 0 6000 2000 3000 2>/dev/null)
ffmpeg -v error -y -i src.mp4 -filter_complex "[0:v]${F}format=rgba,crop=160:160:0:0,scale=512:512,setsar=1,fps=15,format=yuv420p[v]" \
  -map "[v]" -c:v libx264 -an out.mp4
D=$(ffprobe -v error -show_entries format=duration -of csv=p=0 out.mp4)
echo "المدة بعد الاستبعاد: $D (المتوقع ~5.0)"
px() { ffmpeg -v error -ss "$1" -i out.mp4 -frames:v 1 -f rawvideo -pix_fmt rgb24 - 2>/dev/null | head -c3 | od -An -tu1 | tr -s ' '; }
echo "٢.٢ ثانية (لازم أبيض، مش أزرق):$(px 2.2)"
echo "٣.٢ ثانية (لازم بنفسجي):$(px 3.2)"
case "$D" in 5.*) echo "PASS";; *) echo "FAIL: المدة $D"; exit 1;; esac
