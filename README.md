# mc-test-mcp

MCP untuk mengetes server, plugin, dan addon Minecraft dengan game asli di layar virtual tersembunyi (sway headless). Agen AI bisa menyalakan game, masuk ke server atau world, mengetik perintah, mengklik menu, dan memotret layar. Desktop kamu tidak terganggu, karena kursor, keyboard, dan jendela game tes ada di layar virtual sendiri.

- **Java:** client Minecraft Java asli dijalankan langsung dengan `java`, memakai library dan aset yang sudah diunduh Prism Launcher. Bot offline langsung masuk ke server lewat quick play, dan resource pack server diterima otomatis.
- **Banyak bot:** jumlah bot Java bisa ditambah sesuai kebutuhan (`java_add_bots`), dan semuanya main bersama di server yang sama. Nama bot 1 `TestBot`, lalu `TestBot2`, `TestBot3`, dan seterusnya. Yang sudah dicoba dengan 2 bot di server Paper 26.3: chat, `/msg`, `/pay`, `/tpa` sampai benar-benar pindah tempat, PvP (darah turun tiap pukulan), dan vanish dilihat dari bot lain.
- **Bedrock:** Minecraft Bedrock lewat Bedrock on Linux. Bisa masuk dan keluar world, mengetik perintah chat, mengklik, dan memotret.
- **Server Java tes (opsional):** perintah console lewat tmux dan membaca log server.

Hanya untuk Linux. Sudah dicoba di Arch (Omarchy, Hyprland).

## Kebutuhan

- `sway`, `swaymsg`, `grim`, `wayland-scanner`, `gcc`, `libxkbcommon`, `python3`, Node 20 atau lebih baru.
- **Java:** Java 25 (untuk Minecraft 26.x) dan [Prism Launcher](https://prismlauncher.org). Versi Minecraft yang mau dites harus sudah pernah dibuka sekali di Prism, supaya library dan asetnya sudah terunduh.
- **Bedrock:** [Bedrock on Linux](https://github.com/minecraft-linux) sebagai AppImage, sudah login dan pernah dibuka.
- `tmux` kalau mau memakai tool server.

## Pasang

```sh
unzip mc-test-mcp.zip && cd mc-test-mcp
npm install
```

Lalu daftarkan sebagai server MCP lokal. Perintahnya `node /jalur/ke/mc-test-mcp/mcp/server.mjs`.

**OpenCode** (`~/.config/opencode/opencode.json`):

```json
{
  "$schema": "https://opencode.ai/config.json",
  "mcp": {
    "servers": {
      "mc-test": {
        "type": "local",
        "command": ["node", "/jalur/ke/mc-test-mcp/mcp/server.mjs"],
        "environment": {
          "MC_JAVA_VERSION": "26.3",
          "MC_JAVA_SERVER_TMUX": "mcserver",
          "MC_JAVA_SERVER_LOG": "/jalur/ke/server/console.log"
        }
      }
    }
  }
}
```

Tambahkan bagian `mc-test` saja kalau `opencode.json` kamu sudah berisi pengaturan lain.

**Claude Code:**

```sh
claude mcp add mc-test -e MC_JAVA_VERSION=26.3 -- node /jalur/ke/mc-test-mcp/mcp/server.mjs
```

## Pengaturan (env)

| Env | Bawaan | Fungsi |
| --- | --- | --- |
| `MC_JAVA_VERSION` | `26.3` | Versi Minecraft Java yang dijalankan. Harus sudah diunduh Prism. |
| `MC_JAVA_NAME` | `TestBot` | Nama bot 1; bot berikutnya memakai nama ini + nomornya. |
| `MC_JAVA_XMX` | `1G` | Batas heap Java tiap bot. |
| `MC_JAVA_MIN_RAM_MB` | `2500` | RAM yang harus masih tersedia sebelum bot baru dinyalakan. |
| `MC_JAVA_BIN` | Java 25 dari mise, kalau tidak ada `java` di PATH | Program java yang dipakai. |
| `PRISM_DIR` | `~/.local/share/PrismLauncher` | Folder data Prism. |
| `MC_TEST_DATA` | `~/.local/share/mc-test-mcp` | Data client tes (options, log, password bot). |
| `MC_JAVA_SERVER_TMUX` | kosong | Nama sesi tmux tempat console server berjalan. |
| `MC_JAVA_SERVER_LOG` | kosong | File log console server, misalnya hasil `./start.sh 2>&1 \| tee console.log`. |
| `BOL_APP` | `~/Games/BedrockOnLinux/*.AppImage` | AppImage Bedrock on Linux. |
| `MC_BEDROCK_DATA` | folder akun yang terakhir dipakai | Folder `.../Users/<id>/games/com.mojang`. |
| `MC_BEDROCK_INSTALL` | kosong | Perintah shell yang memasang addon kamu ke world tes; dipakai `bedrock_reload`. |
| `MC_BEDROCK_LAYAR` | `bedrock/bedrock.sh` | Script Bedrock lain dengan perintah yang sama. |

Server Java untuk tes sebaiknya `online-mode=false` dan hanya di `127.0.0.1`, karena client tes masuk tanpa akun Microsoft.

## Tool

| Tool | Fungsi |
| --- | --- |
| `java_add_bots` | Tambah 1, 2, 3, atau lebih bot sekaligus (sekitar 11 dtk per bot), bisa langsung login. Berhenti dengan pesan kalau RAM tidak cukup. |
| `java_bots` | Daftar bot yang sedang jalan. |
| `java_start`, `java_stop` | Nyalakan satu bot tertentu, atau matikan satu bot (`all: true` untuk semua). |
| `java_login` | `/login` atau `/register` ke plugin login server. Password tiap bot dibuat sekali di folder datanya. Pesan plugin login biasanya tampil sebagai title, jadi cek dengan `java_screenshot`. |
| `java_command`, `java_type`, `java_keys` | Perintah chat, ketik teks, tekan tombol. |
| `java_click_slot`, `java_hover_slot` | Klik atau tunjuk slot menu chest (slot 0 = kiri atas). Posisinya dihitung dari skala GUI 2. |
| `java_mouse` | Di dunia: pukul (kiri) atau pakai/interaksi (kanan) di bidikan tanpa menggerakkan kursor, bisa ditahan (makan, busur). |
| `java_click`, `java_hover`, `java_screenshot` | Untuk menu: klik atau tunjuk titik layar 1280x720. Foto layar utuh atau sebagian. Di dunia jangan pakai `java_click`, karena kursor yang dipindah ikut memutar kamera. |
| `java_respawn` | Tekan Respawn kalau bot sedang di layar "You Died!" (`java_login` melakukannya sendiri). |
| `java_wait_still`, `java_log` | Tunggu layar tenang, baca log client. |
| `server_command`, `server_log` | Console server Java tes. |
| `bedrock_take_turn`, `bedrock_release` | Ambil dan kembalikan giliran memakai game Bedrock, kalau beberapa agen bekerja bersamaan. |
| `bedrock_start`, `bedrock_stop` | Nyalakan Bedrock sampai menu utama, atau matikan. |
| `bedrock_enter_world`, `bedrock_leave_world`, `bedrock_reload` | Masuk ke world (baris di daftar Play), keluar, pasang addon lalu masuk lagi. |
| `bedrock_command`, `bedrock_click`, `bedrock_keys`, `bedrock_type` | Perintah chat, klik, tombol, ketik. |
| `bedrock_screenshot`, `bedrock_screen_state`, `bedrock_log` | Foto layar, nama layar sekarang (menu, daftar, muat, jeda, chat, dunia, lain), log konten. |

Semua tool `java_*` punya pilihan `bot` (bawaan 1) untuk memilih bot mana yang dikendalikan.

Tanpa MCP, script yang sama bisa dipakai langsung dari terminal, misalnya `java/java.sh mulai`, `java/java.sh perintah "/help"`, `java/java.sh foto a.png`, `bedrock/bedrock.sh mulai`. Daftar perintahnya ada di komentar paling atas tiap script.

## Batasan

- Satu bot Java memakai sekitar 1 GB RAM (diukur di Minecraft 26.3: 0,94-0,98 GB per bot). Supaya ringan, tiap bot memakai render distance 2, 30 fps, grafis minimal, heap 1 GB, dan SerialGC. Bot baru tidak dinyalakan kalau RAM tersisa kurang dari `MC_JAVA_MIN_RAM_MB`, jadi game dan program lain tetap punya ruang. Matikan bot yang tidak dipakai dengan `java_stop`.
- Bedrock hanya satu sekaligus: Bedrock on Linux menjalankan satu game per akun.
- Plugin login dengan batas akun per IP (misalnya AuthMe `max-registrations-per-ip`) akan menolak bot ke sekian, karena semua bot datang dari IP yang sama. Naikkan batas itu di server tes.
- Skala GUI Java dikunci 2. Pengenalan layar Bedrock butuh skala GUI 100%, jadi selama tes `gfx_guiscale_offset` di options.txt Bedrock diubah ke 0 dan dikembalikan saat `bedrock_stop`.
- Bedrock tidak boleh sedang terbuka di desktop saat `bedrock_start`.
- `java_wait_still` bisa habis waktu kalau dunia penuh gerakan (hujan, mob). Itu bukan error game.
- Di world dengan mob, bot survival bisa mati saat tes. Pakai difficulty peaceful atau creative kalau mob tidak sedang dites.
- Kalau sebuah perintah tidak membuka menu, `esc` sesudahnya membuka menu pause dan perintah berikutnya tidak masuk. Foto layar dulu kalau ragu.
