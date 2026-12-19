#!/usr/bin/env bash
# Minecraft Bedrock asli (Bedrock on Linux) di layar virtual 1280x720 (sway headless) untuk mengetes addon tanpa mengganggu desktop.
#   bedrock.sh mulai            nyalakan layar dan game, selesai begitu menu utama tampil (~60-100 dtk; tutup dulu Minecraft di desktop)
#   bedrock.sh foto a.png       ambil gambar layar
#   bedrock.sh klik X Y [1|2]   klik kiri (1) atau kanan (2) di titik itu
#   bedrock.sh tombol esc e     tekan tombol berurutan
#   bedrock.sh ketik "teks"     ketik teks
#   bedrock.sh perintah "/give @s diamond 4" ...   jalankan perintah chat berurutan
#   bedrock.sh tahap            nama layar sekarang: menu, daftar, muat, jeda, chat, dunia, lain (lain = layar container, form, dsb.)
#   bedrock.sh tunggu dunia 30 | diam 5 0.5 | berubah 3    tunggu keadaan layar, lihat lihat.py
#   bedrock.sh masuk [BARIS]    dari menu utama masuk ke world baris BARIS di daftar Play (bawaan 1 = terakhir dimainkan)
#   bedrock.sh keluar           ke daftar world
#   bedrock.sh ulang [BARIS]    keluar, jalankan $MC_BEDROCK_INSTALL (perintah pasang addon milikmu) kalau diisi, lalu masuk lagi
#   bedrock.sh log [n]          baris terakhir log konten game
#   bedrock.sh pinjam NAMA      ambil giliran memakai game (menunggu sampai kosong); kembalikan dengan: bedrock.sh selesai NAMA
#   bedrock.sh stop
# Pengaturan lewat env: BOL_APP (AppImage Bedrock on Linux), MC_BEDROCK_DATA (folder .../games/com.mojang), MC_BEDROCK_INSTALL.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
COMMON=$HERE/../common
DIR=${XDG_RUNTIME_DIR:-/tmp}/mc-test-bedrock; mkdir -p "$DIR"
APP=${BOL_APP:-$(ls "$HOME"/Games/BedrockOnLinux/*.AppImage 2>/dev/null | tail -1 || true)}
BOL=$HOME/.local/share/bedrock-on-linux/compatdata/pfx/drive_c/users/steamuser/AppData/Roaming/Minecraft\ Bedrock
# Folder akun yang terakhir dipakai, kalau MC_BEDROCK_DATA tidak diisi; tiap akun Xbox punya folder Users/<angka> sendiri.
DATA=${MC_BEDROCK_DATA:-$(ls -td "$BOL"/Users/*/games/com.mojang 2>/dev/null | grep -v /Shared/ | head -1 || true)}
OPT=$DATA/minecraftpe/options.txt
[ -f "$DIR/env" ] && . "$DIR/env"
kirim() { printf '%s\n' "$@" >"$DIR/masukan.fifo"; }
lihat() { python3 -I "$HERE/lihat.py" "$@"; }
declare -A K=([esc]=1 [1]=2 [2]=3 [3]=4 [4]=5 [5]=6 [6]=7 [7]=8 [8]=9 [9]=10 [0]=11 [-]=12 [=]=13 [bksp]=14 [tab]=15 [q]=16 [w]=17 [e]=18 [r]=19 [t]=20
  [y]=21 [u]=22 [i]=23 [o]=24 [p]=25 [enter]=28 [ctrl]=29 [a]=30 [s]=31 [d]=32 [f]=33 [g]=34 [h]=35 [j]=36 [k]=37 [l]=38 [;]=39 [shift]=42 [z]=44 [x]=45
  [c]=46 [v]=47 [b]=48 [n]=49 [m]=50 [,]=51 [.]=52 [/]=53 [space]=57 [f1]=59 [f5]=63 [f11]=87 ["'"]=40 ["["]=26 ["]"]=27)
# lihat.py dan koordinat klik diukur di skala GUI penuh; gfx_guiscale_offset lain membuat chat dan menu tidak dikenali.
# Sesi tes memakai 0, pengaturan asli disimpan di options-asli.txt sampai stop. Berkasnya CRLF, jadi hanya angkanya yang diganti.
skala() { sed -n 's/^gfx_guiscale_offset:\(-\{0,1\}[0-9]*\).*/\1/p' "$1"; }
pasang_skala() { sed -i "s/^gfx_guiscale_offset:-\{0,1\}[0-9]*/gfx_guiscale_offset:$1/" "$OPT"; }
opsi_tes() {
  [ -f "$OPT" ] || { echo "options.txt Bedrock tidak ketemu; isi MC_BEDROCK_DATA"; return; }
  # Cadangan masih ada = sesi lalu mati tanpa stop, jadi 0 di options.txt milik tes, bukan pilihan pemilik.
  if [ -f "$DIR/options-asli.txt" ] && [ "$(skala "$OPT")" = 0 ]; then pasang_skala "$(skala "$DIR/options-asli.txt")"; fi
  cp "$OPT" "$DIR/options-asli.txt"; pasang_skala 0
}
# Dipindah, bukan disalin: stop kedua tidak boleh menimpa pengaturan yang diubah pemilik sesudah tes.
opsi_pemilik() { if [ -f "$DIR/options-asli.txt" ]; then cp "$DIR/options-asli.txt" "$OPT" && rm "$DIR/options-asli.txt"; fi; }
case "${1:-}" in
  mulai)
    [ -n "$APP" ] && [ -x "$APP" ] || { echo "AppImage Bedrock on Linux tidak ketemu; isi BOL_APP"; exit 1; }
    if pgrep -f 'content/Minecraft\.Windows\.exe' >/dev/null; then echo "Minecraft sedang jalan, tutup dulu."; exit 1; fi
    [ -x "$DIR/masukan-bedrock" ] || { wayland-scanner client-header "$COMMON/pointer.xml" "$DIR/pointer.h"; wayland-scanner private-code "$COMMON/pointer.xml" "$DIR/pointer.c"
      wayland-scanner client-header "$COMMON/keyboard.xml" "$DIR/keyboard.h"; wayland-scanner private-code "$COMMON/keyboard.xml" "$DIR/keyboard.c"
      gcc -O1 -I"$DIR" -o "$DIR/masukan-bedrock" "$COMMON/masukan.c" "$DIR/pointer.c" "$DIR/keyboard.c" -lwayland-client -lxkbcommon -lm; }
    env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 \
      setsid sway -c "$HERE/sway.conf" >"$DIR/sway.log" 2>&1 & pid=$!
    for _ in $(seq 50); do sock=$(ls "$XDG_RUNTIME_DIR"/sway-ipc.*.$pid.sock 2>/dev/null || true); [ -n "$sock" ] && break; sleep 0.1; done
    swaymsg -s "$sock" exec "sh -c 'echo export SWAYPID=$pid WAYLAND_DISPLAY=\$WAYLAND_DISPLAY DISPLAY=\$DISPLAY > $DIR/env'" >/dev/null
    for _ in $(seq 50); do [ -s "$DIR/env" ] && break; sleep 0.1; done; . "$DIR/env"
    opsi_tes
    rm -f "$DIR/masukan.fifo"; mkfifo "$DIR/masukan.fifo"
    setsid sh -c "exec 3<>'$DIR/masukan.fifo'; exec '$DIR/masukan-bedrock' <&3" >/dev/null 2>&1 &
    sleep 0.5; kirim "a 640 600"
    setsid "$APP" play >"$DIR/main.log" 2>&1 &
    echo "game dibuka, menu utama $(lihat tunggu menu 180 || true)" ;;
  foto) grim -o HEADLESS-1 "$2" ;;
  klik) kirim "a $2 $3" "s 120" "b ${4:-1} 1" "s 60" "b ${4:-1} 0" ;;
  tombol) shift; for n in "$@"; do kirim "k ${K[$n]} 1" "s 60" "k ${K[$n]} 0" "s 60"; done ;;
  ketik) t=$2; for ((i=0;i<${#t};i++)); do c=${t:i:1}; sh=
      case "$c" in ' ') c=space;; '"') c="'"; sh=1;; '{') c='['; sh=1;; '}') c=']'; sh=1;; [A-Z]) c=${c,}; sh=1;; '@') c=2; sh=1;; '_') c=-; sh=1;; ':') c=';'; sh=1;; '~') kirim "k 42 1" "k 41 1" "s 15" "k 41 0" "k 42 0"; continue;; esac
      if [ -n "$sh" ]; then kirim "k 42 1" "k ${K[$c]} 1" "s 15" "k ${K[$c]} 0" "k 42 0" "s 10"; else kirim "k ${K[$c]} 1" "s 15" "k ${K[$c]} 0" "s 10"; fi; done ;;
  # Jeda ada di dalam antrean masukan, karena sleep di sini tidak menahan tombol yang masih antre (perintah terpotong).
  # Chat yang terlambat terbuka membuat angka perintah terketik ke game (ganti slot hotbar), jadi ketik baru dimulai saat chat tampil.
  perintah) shift; for c in "$@"; do kirim "k 20 1" "s 40" "k 20 0"; lihat tunggu chat 1.5 >/dev/null ||
      { kirim "k 20 1" "s 40" "k 20 0"; lihat tunggu chat 3 >/dev/null; } || { echo "chat tidak terbuka: $c"; exit 1; }
      kirim "s 150"; "$0" ketik "$c"; kirim "s 250" "k 28 1" "s 40" "k 28 0" "s 450"; sleep "$(( (1400 + ${#c} * 26) / 1000 )).$(( (1400 + ${#c} * 26) % 1000 / 100 ))"
      lihat tunggu dunia 3 >/dev/null || true; done ;;
  tunggu) shift; lihat "$@" ;;
  tahap) lihat tahap ;;
  kirim) shift; kirim "$@" ;;
  pinjam) until mkdir "$DIR/giliran" 2>/dev/null; do
      if [ -n "$(find "$DIR/giliran" -maxdepth 0 -mmin +25 2>/dev/null)" ]; then rm -rf "$DIR/giliran"; continue; fi
      n=$((${n:-0}+1)); [ $n -gt 100 ] && { echo "masih dipakai $(cat "$DIR/giliran/nama"), coba lagi nanti"; exit 1; }; sleep 1; done
    echo "$2" >"$DIR/giliran/nama"; echo "giliran $2" ;;
  selesai) [ "$(cat "$DIR/giliran/nama" 2>/dev/null)" = "$2" ] && rm -rf "$DIR/giliran"; echo ok ;;
  masuk) baris=${2:-1}; t0=$(date +%s%N)
    for _ in 1 2 3 4 5 6; do
      case "$(lihat tahap)" in
        menu) kirim "a 640 362" "s 60" "b 1 1" "s 60" "b 1 0"; lihat tunggu daftar 15 >/dev/null || true ;;
        daftar-pudar|muat|lain) lihat tunggu daftar 3 >/dev/null || lihat tunggu dunia 60 >/dev/null || true ;;
        # Baris world di daftar Play berjarak 98 px, baris pertama di y 214.
        daftar) kirim "a 500 $((214 + 98 * (baris - 1)))" "s 60" "b 1 1" "s 60" "b 1 0"; lihat tunggu dunia 90 >/dev/null || true ;;
        dunia) awk -v t="$(( $(date +%s%N) - t0 ))" -v n="$baris" 'BEGIN{printf "masuk (baris %d) %.1fs\n", n, t/1e9}'; exit 0 ;;
      esac
    done; echo "masuk gagal: layar $(lihat tahap)"; exit 1 ;;
  keluar)
    # Menu atau chat yang masih terbuka ditutup dulu, supaya Esc berikutnya membuka menu jeda.
    for _ in 1 2 3 4 5 6; do
      case "$(lihat tahap)" in
        dunia) kirim "k 1 1" "s 40" "k 1 0"; lihat tunggu jeda 3 >/dev/null || true ;;
        lain) kirim "k 1 1" "s 40" "k 1 0"; lihat tunggu dunia 2 >/dev/null || true ;;
        jeda) kirim "a 376 468" "s 60" "b 1 1" "s 60" "b 1 0"; lihat tunggu daftar 30 >/dev/null || true ;;
        daftar|daftar-pudar|menu) exit 0 ;;
        muat) lihat tunggu daftar 30 >/dev/null || true ;;
      esac
    done; echo "keluar gagal: layar $(lihat tahap)"; exit 1 ;;
  ulang) "$0" keluar; if [ -n "${MC_BEDROCK_INSTALL:-}" ]; then sh -c "$MC_BEDROCK_INSTALL"; fi; "$0" masuk "${2:-1}" ;;
  log) tail -n "${2:-30}" "$(ls -t "$BOL"/logs/ContentLog* | head -1)" ;;
  stop) [ -n "$APP" ] && "$APP" instances close --all || true; sleep 3; kill "${SWAYPID:-0}" 2>/dev/null || true; pkill -x masukan-bedrock || true
    rm -f "$DIR/env"; opsi_pemilik ;;
  *) sed -n 2,17p "$0" ;;
esac
