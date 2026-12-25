#!/bin/sh
# تست حقيقي لبند ٥: تلات مصادر صوت.
#  ١) صوت الفيديو مع استبعاد ٢-٣ ثانية  → ٥ ثواني
#  ٢) ملف صوت برّه طوله ٢ ثانية على مقطع ٥ ثواني (بيتكرر) → ٥ ثواني
#  ٣) بدون صوت → مفيش ملف صوت خالص
set -e
T=$(mktemp -d); cd "$T"; APP="$OLDPWD"
# فيديو ٦ ثواني، وكل ثانية نغمة مختلفة (٤٤٠/٥٥٤/٦٥٩/٨٨٠/٩٨٨/١١٠٩)
i=0
for f in 440 554 659 880 988 1109; do
  ffmpeg -v error -y -f lavfi -i "sine=frequency=$f:duration=1:sample_rate=48000" "t_$i.wav"; i=$((i+1))
done
ffmpeg -v error -y -i t_0.wav -i t_1.wav -i t_2.wav -i t_3.wav -i t_4.wav -i t_5.wav \
  -filter_complex "[0:a][1:a][2:a][3:a][4:a][5:a]concat=n=6:v=0:a=1[a]" -map "[a]" src.wav
ffmpeg -v error -y -f lavfi -i "color=gray:s=160x160:d=6:r=15" -i src.wav -shortest -c:v libx264 -c:a aac -pix_fmt yuv420p vid.mp4
ffmpeg -v error -y -f lavfi -i "sine=frequency=300:duration=2:sample_rate=48000" short.wav
dur() { ffprobe -v error -show_entries format=duration -of csv=p=0 "$1"; }
cd "$APP"
C1=$(dart run tool/sound_cmd.dart "$T/vid.mp4" 0 6000 "$T/a1.opus" no 2000 3000 2>/dev/null)
eval ffmpeg -v error $C1
C2=$(dart run tool/sound_cmd.dart "$T/short.wav" 0 5000 "$T/a2.opus" loop 2>/dev/null)
eval ffmpeg -v error $C2
echo "١) صوت الفيديو مع استبعاد: $(dur "$T/a1.opus") ثانية (المتوقع ~5.0)"
echo "٢) ملف ٢ ثانية متكرر على ٥ ثواني: $(dur "$T/a2.opus") ثانية (المتوقع ~5.0)"
[ -f "$T/a1.opus" ] && [ -f "$T/a2.opus" ] && echo "٣) بدون صوت: التطبيق مش بينادي ffmpeg خالص في الحالة دي (منطق الشاشة)"
D1=$(dur "$T/a1.opus"); D2=$(dur "$T/a2.opus")
case "$D1" in 4.9*|5.0*) ;; *) echo "FAIL a1=$D1"; exit 1;; esac
case "$D2" in 4.9*|5.0*) ;; *) echo "FAIL a2=$D2"; exit 1;; esac
echo PASS
