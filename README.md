# mc-test-mcp

MCP untuk mengetes server dan addon Minecraft dengan game asli di layar virtual tersembunyi (sway headless). Desktop pemilik tidak terganggu: kursor, keyboard, dan jendela game tes semuanya ada di layar virtual sendiri.

- **Java:** client Minecraft Java asli (bawaan 26.3) dijalankan langsung dengan `java`, memakai library dan aset yang sudah diunduh Prism Launcher. Nama offline `KiwBot`, langsung masuk ke server lewat quick play, resource pack server diterima otomatis.
- **Bedrock:** membungkus `ForgeMine/tools/game/layar.sh` yang sudah ada (giliran, masuk/keluar world, perintah, foto).
- **Server Java tes:** perintah console lewat tmux `kiwtest` dan log `kiwjava-testserver/console.log`.

## Pakai

Terdaftar di `~/.config/opencode/opencode.json` sebagai server MCP `mc-test` (aktif di sesi OpenCode berikutnya). Tool utama:

| Tool | Fungsi |
| --- | --- |
| `java_start`, `java_stop` | Nyalakan client Java dan masuk server (~11 dtk sampai di dunia), atau matikan. |
| `java_login` | `/login` atau `/register` ke plugin login server; password bot dibuat sekali di folder data. |
| `java_command`, `java_type`, `java_keys` | Perintah chat, ketik teks, tekan tombol. |
| `java_click_slot`, `java_hover_slot` | Klik atau tunjuk slot menu chest (slot 0 = kiri atas), posisi dihitung dari skala GUI 2. |
| `java_click`, `java_hover`, `java_screenshot` | Klik/tunjuk titik layar 1280x720, foto layar utuh atau sebagian. |
| `java_wait_still`, `java_log` | Tunggu layar tenang, baca log client. |
| `server_command`, `server_log` | Console server Java tes. |
| `bedrock_*` | Sama seperti `layar.sh`: `take_turn`/`release` wajib sebelum mengirim input. |

Tanpa MCP, script yang sama bisa dipakai langsung: `java/java.sh mulai`, `java/java.sh perintah "/menu"`, `java/java.sh foto a.png`, dan seterusnya (lihat komentar di atas `java/java.sh`).

## Kebutuhan

- `sway`, `grim`, `wayland-scanner`, `gcc`, `tmux`, Node 24, Java 25 (lewat mise).
- Versi Minecraft Java yang dites harus sudah pernah dibuka sekali di Prism, supaya library dan asetnya ada.

## Batasan

- Hanya satu client Java tes sekaligus. Data client (options, log, password bot) ada di `~/.local/share/mc-test-mcp/java`.
- `java_wait_still` bisa habis waktu kalau dunia penuh gerakan (hujan, mob); itu bukan error game.
- Bedrock tetap memakai satu game bergantian dengan agen lain; aturannya ada di skill `minecraft-layar-tes`.
