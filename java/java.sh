#!/usr/bin/env bash
# Minecraft Java asli di layar virtual 1280x720 (sway headless) untuk mengetes plugin server tanpa mengganggu desktop.
#   java.sh mulai [ALAMAT]        nyalakan layar dan client, masuk ke server (bawaan 127.0.0.1:25565), selesai begitu pemain ada di dunia
#   java.sh foto a.png [X Y L T]  ambil gambar layar, atau potongan X,Y lebar L tinggi T (piksel layar)
#   java.sh klik X Y [1|2]        klik kiri (1) atau kanan (2) di titik itu
#   java.sh arah X Y              gerakkan kursor saja (untuk membaca tooltip)
#   java.sh slot N [BARIS] [1|2] [shift]   klik slot N menu chest yang terbuka (BARIS = jumlah baris chest, bawaan 6)
#   java.sh tunjuk N [BARIS]      kursor ke slot N tanpa klik (tooltip)
#   java.sh tombol esc e          tekan tombol berurutan
#   java.sh ketik "teks"          ketik teks
#   java.sh perintah "/menu" ...  jalankan perintah chat berurutan
#   java.sh akun                  login ke plugin login server (daftar dulu kalau belum)
#   java.sh diam [MAKS] [LAMA]    tunggu layar tenang (bawaan 5 dtk, tenang 0,5 dtk)
#   java.sh log [n]               baris terakhir log client
#   java.sh stop
# Skala GUI dikunci 2 (640x360 satuan GUI), jadi rumus posisi slot di `slot` selalu berlaku.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
COMMON=$HERE/../common
DIR=${XDG_RUNTIME_DIR:-/tmp}/mc-test-java; mkdir -p "$DIR"
DATA=${MC_TEST_DATA:-$HOME/.local/share/mc-test-mcp}/java
VERSI=${MC_JAVA_VERSION:-26.3}
NAMA=${MC_JAVA_NAME:-TestBot}
# Java 25 dari mise kalau ada, kalau tidak java di PATH; MC_JAVA_BIN menang atas keduanya.
JAVA=${MC_JAVA_BIN:-$(d=$(mise where java@temurin-25 2>/dev/null) && echo "$d/bin/java" || command -v java)}
SKALA=2
[ -f "$DIR/env" ] && . "$DIR/env"
kirim() { printf '%s\n' "$@" >"$DIR/masukan.fifo"; }
declare -A K=([esc]=1 [1]=2 [2]=3 [3]=4 [4]=5 [5]=6 [6]=7 [7]=8 [8]=9 [9]=10 [0]=11 [-]=12 [=]=13 [bksp]=14 [tab]=15 [q]=16 [w]=17 [e]=18 [r]=19 [t]=20
  [y]=21 [u]=22 [i]=23 [o]=24 [p]=25 [enter]=28 [ctrl]=29 [a]=30 [s]=31 [d]=32 [f]=33 [g]=34 [h]=35 [j]=36 [k]=37 [l]=38 [;]=39 [shift]=42 [z]=44 [x]=45
  [c]=46 [v]=47 [b]=48 [n]=49 [m]=50 [,]=51 [.]=52 [/]=53 [space]=57 [f1]=59 [f2]=60 [f3]=61 [f5]=63 [f11]=87 ["'"]=40 ["["]=26 ["]"]=27 ["\\"]=43)
# Titik tengah slot N dalam piksel layar. Rumus layar container vanilla: jendela 176 x (114 + 18*BARIS) di tengah layar GUI,
# slot chest mulai (8, 18), inventory pemain mulai 18*BARIS + 31, hotbar 18*BARIS + 89. Pembagian bulat seperti di game.
titik_slot() { local n=$1 b=$2 kiri atas x y
  kiri=$(( (1280 / SKALA - 176) / 2 )); atas=$(( (720 / SKALA - (114 + 18 * b)) / 2 ))
  if [ "$n" -lt $((9 * b)) ]; then x=$((8 + 18 * (n % 9))); y=$((18 + 18 * (n / 9)))
  elif [ "$n" -lt $((9 * b + 27)) ]; then m=$((n - 9 * b)); x=$((8 + 18 * (m % 9))); y=$((18 * b + 31 + 18 * (m / 9)))
  else m=$((n - 9 * b - 27)); x=$((8 + 18 * m)); y=$((18 * b + 89)); fi
  echo $(( (kiri + x + 8) * SKALA )) $(( (atas + y + 8) * SKALA )); }
siapkan_data() {
  mkdir -p "$DATA"
  # Hanya dibuat sekali; pemain tes boleh mengubahnya. pauseOnLostFocus mati karena layar virtual tidak selalu memberi fokus.
  [ -f "$DATA/options.txt" ] || printf '%s\n' "guiScale:$SKALA" renderDistance:4 simulationDistance:5 maxFps:60 fullscreen:false \
    pauseOnLostFocus:false narrator:0 tutorialStep:none skipMultiplayerWarning:true joinedFirstServer:true onboardAccessibility:false \
    soundCategory_master:0.0 'lang:en_us' >"$DATA/options.txt"
  sed -i "s/^guiScale:.*/guiScale:$SKALA/" "$DATA/options.txt"
  python3 -I "$HERE/server-list.py" "$DATA/servers.dat" "$1"
}
case "${1:-}" in
  mulai)
    if [ -f "$DIR/env" ] && kill -0 "${JAVAPID:-0}" 2>/dev/null; then echo "client tes sudah jalan (pid $JAVAPID)"; exit 0; fi
    ALAMAT=${2:-127.0.0.1:25565}
    [ -x "$DIR/masukan-java" ] || { wayland-scanner client-header "$COMMON/pointer.xml" "$DIR/pointer.h"; wayland-scanner private-code "$COMMON/pointer.xml" "$DIR/pointer.c"
      wayland-scanner client-header "$COMMON/keyboard.xml" "$DIR/keyboard.h"; wayland-scanner private-code "$COMMON/keyboard.xml" "$DIR/keyboard.c"
      gcc -O1 -I"$DIR" -o "$DIR/masukan-java" "$COMMON/masukan.c" "$DIR/pointer.c" "$DIR/keyboard.c" -lwayland-client -lxkbcommon -lm; }
    siapkan_data "$ALAMAT"
    env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 \
      setsid sway -c "$HERE/sway.conf" >"$DIR/sway.log" 2>&1 & pid=$!
    for _ in $(seq 50); do sock=$(ls "$XDG_RUNTIME_DIR"/sway-ipc.*.$pid.sock 2>/dev/null || true); [ -n "$sock" ] && break; sleep 0.1; done
    swaymsg -s "$sock" exec "sh -c 'echo export SWAYPID=$pid WAYLAND_DISPLAY=\$WAYLAND_DISPLAY DISPLAY=\$DISPLAY > $DIR/env'" >/dev/null
    for _ in $(seq 50); do [ -s "$DIR/env" ] && break; sleep 0.1; done; . "$DIR/env"
    rm -f "$DIR/masukan.fifo"; mkfifo "$DIR/masukan.fifo"
    setsid sh -c "exec 3<>'$DIR/masukan.fifo'; exec '$DIR/masukan-java' <&3" >/dev/null 2>&1 &
    mapfile -d '' ARGS < <(python3 -I "$HERE/luncur.py" "$VERSI" "$NAMA" "$DATA" "$ALAMAT")
    # Log sesi lama dibuang dulu; kalau tidak, pemeriksaan di bawah langsung lolos dari log kemarin.
    : >"$DATA/client.out"; rm -f "$DATA/logs/latest.log"
    (cd "$DATA" && exec setsid "$JAVA" "${ARGS[@]}" >"$DATA/client.out" 2>&1) & jp=$!
    echo "export JAVAPID=$jp" >>"$DIR/env"
    # Selesai begitu log client mencatat dunia termuat; resource pack server dimuat sesudahnya, jadi tunggu layar tenang juga.
    for i in $(seq 240); do
      kill -0 $jp 2>/dev/null || { echo "client mati, lihat: java.sh log"; tail -5 "$DATA/client.out"; exit 1; }
      grep -q "Loaded [0-9]* advancements\|Started [0-9]* sound\|logged in with entity" "$DATA/logs/latest.log" 2>/dev/null && grep -q "Connecting to" "$DATA/logs/latest.log" && break
      sleep 0.5
    done
    [ "$i" -lt 240 ] || { echo "client belum masuk dunia setelah 120 dtk, lihat: java.sh log"; exit 1; }
    python3 -I "$HERE/layar.py" diam 30 1.5 >/dev/null || true
    echo "client tes di dunia ($NAMA @ $ALAMAT) setelah $((i / 2)) dtk" ;;
  foto) if [ $# -ge 6 ]; then grim -g "$3,$4 $5x$6" "$2"; else grim -o HEADLESS-1 "$2"; fi ;;
  klik) kirim "a $2 $3" "s 80" "b ${4:-1} 1" "s 60" "b ${4:-1} 0" "s 60" ;;
  arah) kirim "a $2 $3" "s 120" ;;
  slot) read -r x y < <(titik_slot "$2" "${3:-6}")
    if [ "${5:-}" = shift ]; then kirim "k 42 1" "a $x $y" "s 80" "b ${4:-1} 1" "s 60" "b ${4:-1} 0" "s 40" "k 42 0" "s 60"
    else kirim "a $x $y" "s 80" "b ${4:-1} 1" "s 60" "b ${4:-1} 0" "s 60"; fi ;;
  tunjuk) read -r x y < <(titik_slot "$2" "${3:-6}"); kirim "a $x $y" "s 150" ;;
  tombol) shift; for n in "$@"; do kirim "k ${K[$n]} 1" "s 60" "k ${K[$n]} 0" "s 60"; done ;;
  ketik) t=$2; for ((i=0;i<${#t};i++)); do c=${t:i:1}; sh=
      case "$c" in ' ') c=space;; '"') c="'"; sh=1;; '{') c='['; sh=1;; '}') c=']'; sh=1;; [A-Z]) c=${c,}; sh=1;; '@') c=2; sh=1;; '_') c=-; sh=1;;
        ':') c=';'; sh=1;; '!') c=1; sh=1;; '#') c=3; sh=1;; '$') c=4; sh=1;; '%') c=5; sh=1;; '&') c=7; sh=1;; '*') c=8; sh=1;; '(') c=9; sh=1;; ')') c=0; sh=1;;
        '<') c=,; sh=1;; '>') c=.; sh=1;; '?') c=/; sh=1;; '+') c==; sh=1;; '|') c='\'; sh=1;; '~') kirim "k 42 1" "k 41 1" "s 15" "k 41 0" "k 42 0"; continue;; esac
      if [ -n "$sh" ]; then kirim "k 42 1" "k ${K[$c]} 1" "s 15" "k ${K[$c]} 0" "k 42 0" "s 10"; else kirim "k ${K[$c]} 1" "s 15" "k ${K[$c]} 0" "s 10"; fi; done ;;
  # Jeda ada di antrean masukan (s MS), karena sleep di sini tidak menahan tombol yang masih antre dan perintah bisa terpotong.
  perintah) shift; for c in "$@"; do kirim "k 20 1" "s 40" "k 20 0" "s 250"; "$0" ketik "$c"; kirim "s 150" "k 28 1" "s 40" "k 28 0" "s 300"
      sleep "$(( (600 + ${#c} * 30) / 1000 )).$(( (600 + ${#c} * 30) % 1000 / 100 ))"; done ;;
  # Plugin login server offline-mode (/register dan /login, seperti AuthMe atau KiwEssentials). Password bot dibuat sekali dan hanya disimpan di folder data.
  akun) [ -f "$DATA/password" ] || (umask 077; head -c 32 /dev/urandom | base64 | tr -dc 'a-zA-Z0-9' | head -c 16 >"$DATA/password")
    p=$(cat "$DATA/password"); "$0" perintah "/login $p"; sleep 0.5; "$0" perintah "/register $p $p" ;;
  diam) python3 -I "$HERE/layar.py" diam "${2:-5}" "${3:-0.5}" ;;
  log) tail -n "${2:-30}" "$DATA/logs/latest.log" ;;
  stop) kill "${JAVAPID:-0}" 2>/dev/null || true; for _ in $(seq 30); do kill -0 "${JAVAPID:-0}" 2>/dev/null || break; sleep 0.2; done
    kill -9 "${JAVAPID:-0}" 2>/dev/null || true; kill "${SWAYPID:-0}" 2>/dev/null || true
    pkill -f "$DIR/masukan-java" || true; rm -f "$DIR/env"; echo ok ;;
  *) sed -n 2,15p "$0" ;;
esac
