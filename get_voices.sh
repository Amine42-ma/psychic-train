#!/bin/sh
# downloads the new commentator voice (Higgsfield) and prepares the mp3 files
set -e
command -v ffmpeg >/dev/null || sudo apt-get install -y -q ffmpeg
B=https://d8j0ntlcm91z4.cloudfront.net/user_3NoXBPO7r2uUika3fvXYEw0IPED/hf_20261222_05
FX="highpass=f=90,acompressor=threshold=-18dB:ratio=3,aecho=0.8:0.85:55:0.18,loudnorm=I=-14:TP=-1.5"
V=https://d8j0ntlcm91z4.cloudfront.net/user_3KCHH2nCmavgJKmf9sb0m1f30cf/hf_20261222_055
v(){ curl -fsSL -o x.tmp ${V}$1.mp3; ffmpeg -y -loglevel error -i x.tmp -af "${3:-$FX}" -ar 44100 voice_$2.mp3; }
v 111_ffec9b07-70ef-451e-9b12-20d88d69859e 01_start
v 130_c9a99064-adbf-4737-a4ad-7cade499f7d3 02_goal
v 111_2ecbbc3e-c079-4271-ba17-3ad24a68f475 02b_goal
v 111_07aaa104-24ba-447f-923e-c6d176843085 03_own_goal
v 140_ff1ed7c3-fe24-4132-86eb-b37aef9ec9d7 04_overtime
v 143_dcc6a68a-f4aa-43f7-a5f5-2899012e8928 05_final
v 130_410e1696-7aa1-4d85-bc31-777bb82df891 06_mvp
v 111_b5f347fb-0a87-441f-82ed-0bda484a755a 30s
v 111_89a193a2-354e-47df-b84d-1399297c630e save
v 112_96ee42b9-02ba-4ac3-aef9-fed9adedc9a0 07_win
v 111_b21a9709-eed4-4bd7-a88d-73abbcc2f797 08_lose
v 147_f2bb29f9-8c8c-49e6-8dd2-4cc090e3aabe 10s
v 151_b28aaa98-07a3-4659-8eaa-f20ca9248570 hattrick
v 154_6e35ad35-6703-4386-b849-24dfce6c0baa miss
# names are mastered louder than the rest
N="highpass=f=90,acompressor=threshold=-18dB:ratio=3,aecho=0.8:0.85:55:0.18,loudnorm=I=-10:TP=-1"
v 158_241792ca-ddb8-4a07-910a-2409eca6f832 name_0 "$N"
v 201_08276cd1-7a6d-4bc3-97ac-9ba7601ca2c1 name_1 "$N"
v 204_3cf74b0b-1cf4-46ca-920e-297881f0c8e6 name_2 "$N"
v 208_c8509fdd-f59b-4acf-adf0-2dd1013a5077 name_3 "$N"
v 213_0383df64-0f22-4183-a982-d3d1b3af20a7 name_4 "$N"
v 216_ddffe9de-ff7b-4e7c-84b4-4aff7ebfad72 name_5 "$N"
v 220_5182dbaf-0f46-4682-ba7b-e5154d5abc2f name_6 "$N"
v 224_18a055e1-db1d-4d72-a03b-05e21763ab5d name_7 "$N"
v 953_5b4f9071-fed0-4faa-8e9d-feb6b42eb4f1 welcome
v 956_c8a89341-e52e-49f3-a2e5-3b52e3a9629a resume
V=${V%55}60
v 028_fbdcc406-9c58-47ef-9e4f-6b639c146791 equal
v 032_2c8c24b8-9de3-4bfa-9020-e325c2acfaa8 comeback
v 036_f3ef1983-7625-468a-b39a-2c92f9190ae3 dominate
v 039_8fe95d41-378c-4d22-88a6-8141e498769c 1min

# new effects and match music
g(){ curl -fsSL -o x.tmp ${B}$1.mp3; o=$2; shift 2; ffmpeg -y -loglevel error -i x.tmp "$@" $o; }
g 0540_0490f185-8143-4ec8-9759-8114d8e37479 goal.wav -ar 44100 -ac 1
g 0603_f2d6297d-c437-41c7-8302-93e00d5b7be8 explosion.wav -ar 44100 -ac 1
g 0612_d7d9cda2-ae35-4eeb-9b88-35927f522f57 crash.wav -ar 44100 -ac 1
g 0624_7ba18d12-cfeb-4384-95ec-f7d6b5f9d7ac turbo.ogg -ac 1 -c:a libvorbis
g 0552_583916ea-27fd-4f0f-9245-3b509e764868 music_game.mp3 -af loudnorm=I=-16 -ar 44100
rm x.tmp

# صوت المعلّق من خدمة الأسماء (نفس صوت أسماء اللاعبين)
URL=$(sed -n 's/^const URL := "\(.*\)"/\1/p' name_voice.gd)
if [ -n "$URL" ]; then
  for k in 01_start 02_goal 02b_goal 03_own_goal 04_overtime 05_final 06_mvp 07_win 08_lose 10s 30s 1min save miss hattrick welcome resume equal comeback dominate name_0 name_1 name_2 name_3 name_4 name_5 name_6 name_7; do
    curl -fsS --retry 6 --retry-delay 15 "${URL%/}/line/$k" -o voice_$k.mp3
  done
fi

# مؤثرات Higgsfield الجديدة (تأتي بعد القديمة فتحل محلها)
S=https://d8j0ntlcm91z4.cloudfront.net/user_3NqZq0xrZGma1xJrUM0OKcU1Csc/hf_20261222_221
T="silenceremove=start_periods=1:start_threshold=-45dB"
s(){ curl -fsSL -o x.tmp ${S}$1.mp3; ffmpeg -y -loglevel error -i x.tmp -af "$T" -ar 44100 -ac 1 -c:a pcm_s16le $2.wav; }
s 733_17b72f2d-21cb-4a09-b80c-41c18f5a8b0e goal
s 733_03230dbe-c8a4-46c8-9628-e6134af36db1 hit
s 745_81b45534-720a-454b-8a04-16709ee9a119 jump
s 733_ebc1809e-050e-484c-b222-f74985d02b31 dodge
s 754_a93d30e5-5cac-4eb4-9c54-b897fa3c5972 pad
s 805_c87b5be7-6be6-4559-b8f7-5ccbce9472d2 bump
s 733_29f55ff3-5e32-46e1-903a-8bf8ef021899 cheer
curl -fsSL -o x.tmp ${S}734_bb0777a6-8042-4ab3-ac90-939a2bb91f97.mp3
ffmpeg -y -loglevel error -ss 0.5 -t 3 -i x.tmp -ac 1 -c:a libvorbis turbo.ogg
rm x.tmp

# المعلّق بالإنجليزية (VoiceRSS، نفس مفتاح أصوات الأسماء). فشل أي سطر لا يوقف البناء
K=$(sed -n 's/^const KEY := "\(.*\)"/\1/p' name_voice.gd)
en(){ if curl -fsS --retry 3 -G https://api.voicerss.org/ -d key="$K" -d hl=en-us -d v=John -d c=MP3 -d f=44khz_16bit_mono --data-urlencode "src=$2" -o x.tmp && [ "$(head -c 5 x.tmp)" != ERROR ]; then mv x.tmp voice_en_$1.mp3; else echo "::warning::no English voice: $1"; fi; }
rm -f x.tmp
rm -f x.tmp

# مكتبة محرك الأسماء (يشغّل make_names.py في خطوة البناء التالية)
pip install -q --break-system-packages sherpa-onnx numpy || echo "::warning::name engine not installed"
