#!/usr/bin/env node
// MCP untuk mengetes Minecraft di layar virtual tersembunyi: client Java asli (java/java.sh) dan Bedrock
// (bedrock/bedrock.sh). Setiap tool memanggil script yang sama dengan yang dipakai manual, jadi hasil
// tes lewat MCP dan lewat terminal selalu sama.
import { execFile } from "node:child_process";
import { readFile, mkdtemp, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import { z } from "zod";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const JAVA_SH = join(ROOT, "java", "java.sh");
// Script Bedrock lain dengan perintah yang sama boleh dipakai, supaya giliran tetap satu kunci dengan alat lama.
const BEDROCK_SH = process.env.MC_BEDROCK_LAYAR || join(ROOT, "bedrock", "bedrock.sh");
// Server Java tes yang console-nya berjalan di tmux dan ditulis ke file log, misalnya: ./start.sh | tee console.log
const SERVER_TMUX = process.env.MC_JAVA_SERVER_TMUX ?? "";
const SERVER_LOG = process.env.MC_JAVA_SERVER_LOG ?? "";
const NO_SERVER = { ok: false, text: "Isi MC_JAVA_SERVER_TMUX dan MC_JAVA_SERVER_LOG di konfigurasi MCP untuk memakai tool server." };

function run(file, args, timeoutMs = 120_000) {
  return new Promise((resolve) => {
    execFile(file, args, { timeout: timeoutMs, maxBuffer: 8 << 20 }, (error, stdout, stderr) => {
      const out = `${stdout}${stderr}`.trim();
      resolve({ ok: !error, text: out || (error ? String(error.message) : "ok") });
    });
  });
}

const text = (result) => ({ content: [{ type: "text", text: result.text }], isError: !result.ok });

// Foto disimpan ke folder sementara lalu dikirim sebagai gambar, supaya agen benar-benar melihat layarnya.
async function photo(script, extra) {
  const dir = await mkdtemp(join(tmpdir(), "mc-test-"));
  const file = join(dir, "layar.png");
  try {
    const result = await run(script, ["foto", file, ...extra], 20_000);
    if (!result.ok) {
      return text(result);
    }
    const data = (await readFile(file)).toString("base64");
    return { content: [{ type: "image", data, mimeType: "image/png" }] };
  } finally {
    await rm(dir, { recursive: true, force: true });
  }
}

const server = new McpServer({ name: "mc-test", version: "0.1.0" });
const region = {
  x: z.number().int().optional().describe("Kiri potongan, piksel layar 1280x720"),
  y: z.number().int().optional(),
  width: z.number().int().optional(),
  height: z.number().int().optional(),
};
const button = z.enum(["left", "right"]).default("left");
const buttonCode = (b) => (b === "right" ? "2" : "1");

// ---- Java ----
server.tool("java_start", "Nyalakan client Minecraft Java tersembunyi (1280x720, skala GUI 2) dan masuk ke server. Selesai saat pemain di dunia.",
  { address: z.string().default("127.0.0.1:25565") },
  async ({ address }) => text(await run(JAVA_SH, ["mulai", address], 300_000)));
server.tool("java_stop", "Matikan client Java tes dan layarnya.", {}, async () => text(await run(JAVA_SH, ["stop"])));
server.tool("java_login", "Login ke plugin login server offline-mode (daftar otomatis kalau belum). Password bot disimpan lokal.", {},
  async () => text(await run(JAVA_SH, ["akun"])));
server.tool("java_screenshot", "Foto layar client Java, utuh atau sebagian (x, y, width, height dalam piksel 1280x720).", region,
  async ({ x, y, width, height }) => photo(JAVA_SH, x === undefined ? [] : [String(x), String(y), String(width), String(height)]));
server.tool("java_command", "Ketik perintah chat berurutan di client Java, contoh [\"/menu\"].", { commands: z.array(z.string()).min(1) },
  async ({ commands }) => text(await run(JAVA_SH, ["perintah", ...commands])));
server.tool("java_type", "Ketik teks apa adanya (layar input harus sudah terbuka).", { text: z.string() },
  async ({ text: value }) => text(await run(JAVA_SH, ["ketik", value])));
server.tool("java_keys", "Tekan tombol berurutan: esc, e, t, enter, f1, f3, f5, 1-9, huruf, dsb.", { keys: z.array(z.string()).min(1) },
  async ({ keys }) => text(await run(JAVA_SH, ["tombol", ...keys])));
server.tool("java_click", "Klik di titik layar (piksel 1280x720).", { x: z.number().int(), y: z.number().int(), button },
  async ({ x, y, button: b }) => text(await run(JAVA_SH, ["klik", String(x), String(y), buttonCode(b)])));
server.tool("java_hover", "Gerakkan kursor ke titik layar tanpa klik (untuk tooltip).", { x: z.number().int(), y: z.number().int() },
  async ({ x, y }) => text(await run(JAVA_SH, ["arah", String(x), String(y)])));
server.tool("java_click_slot", "Klik slot menu chest yang terbuka. Slot 0 = kiri atas chest; sesudah chest: inventory pemain lalu hotbar.",
  { slot: z.number().int().min(0), rows: z.number().int().min(1).max(6).default(6), button, shift: z.boolean().default(false) },
  async ({ slot, rows, button: b, shift }) =>
    text(await run(JAVA_SH, ["slot", String(slot), String(rows), buttonCode(b), ...(shift ? ["shift"] : [])])));
server.tool("java_hover_slot", "Arahkan kursor ke slot chest tanpa klik, untuk membaca tooltip.",
  { slot: z.number().int().min(0), rows: z.number().int().min(1).max(6).default(6) },
  async ({ slot, rows }) => text(await run(JAVA_SH, ["tunjuk", String(slot), String(rows)])));
server.tool("java_wait_still", "Tunggu layar client Java tenang (menu selesai terbuka, pack selesai dimuat).",
  { max_seconds: z.number().default(5), quiet_seconds: z.number().default(0.5) },
  async ({ max_seconds, quiet_seconds }) => text(await run(JAVA_SH, ["diam", String(max_seconds), String(quiet_seconds)])));
server.tool("java_log", "Baris terakhir log client Java.", { lines: z.number().int().default(30) },
  async ({ lines }) => text(await run(JAVA_SH, ["log", String(lines)])));

// ---- Server Java (console di tmux) ----
server.tool("server_command", "Jalankan perintah di console server Java tes (tanpa garis miring), lalu tampilkan log sesudahnya.",
  { command: z.string(), wait_ms: z.number().int().default(1500) },
  async ({ command, wait_ms }) => {
    if (!SERVER_TMUX || !SERVER_LOG) {
      return text(NO_SERVER);
    }
    const before = (await readFile(SERVER_LOG, "utf8").catch(() => "")).length;
    const sent = await run("tmux", ["send-keys", "-t", SERVER_TMUX, command, "Enter"]);
    if (!sent.ok) {
      return text(sent);
    }
    await new Promise((r) => setTimeout(r, wait_ms));
    const after = await readFile(SERVER_LOG, "utf8").catch(() => "");
    return text({ ok: true, text: after.slice(before).trim() || "(tidak ada log baru)" });
  });
server.tool("server_log", "Baris terakhir log server Java tes, bisa disaring.", { lines: z.number().int().default(40), filter: z.string().optional() },
  async ({ lines, filter }) => {
    if (!SERVER_LOG) {
      return text(NO_SERVER);
    }
    let all = (await readFile(SERVER_LOG, "utf8")).split("\n");
    if (filter) {
      all = all.filter((line) => line.includes(filter));
    }
    return text({ ok: true, text: all.slice(-lines).join("\n") });
  });

// ---- Bedrock (bedrock/bedrock.sh) ----
server.tool("bedrock_take_turn", "Ambil giliran memakai game Bedrock tes (wajib sebelum mengirim input). Kembalikan dengan bedrock_release.",
  { name: z.string() }, async ({ name }) => text(await run(BEDROCK_SH, ["pinjam", name], 130_000)));
server.tool("bedrock_release", "Kembalikan giliran game Bedrock tes.", { name: z.string() },
  async ({ name }) => text(await run(BEDROCK_SH, ["selesai", name])));
server.tool("bedrock_start", "Nyalakan Minecraft Bedrock di layar virtual sampai menu utama.", {},
  async () => text(await run(BEDROCK_SH, ["mulai"], 300_000)));
server.tool("bedrock_stop", "Matikan Bedrock tes dan kembalikan pengaturan game pemilik.", {},
  async () => text(await run(BEDROCK_SH, ["stop"], 60_000)));
server.tool("bedrock_enter_world", "Masuk ke world dari menu utama. row = baris di daftar Play (1 = terakhir dimainkan).",
  { row: z.number().int().min(1).default(1) }, async ({ row }) => text(await run(BEDROCK_SH, ["masuk", String(row)], 180_000)));
server.tool("bedrock_leave_world", "Keluar ke daftar world.", {}, async () => text(await run(BEDROCK_SH, ["keluar"], 60_000)));
server.tool("bedrock_reload", "Keluar, pasang addon terbaru (perintah MC_BEDROCK_INSTALL), lalu masuk lagi ke world baris row.",
  { row: z.number().int().min(1).default(1) }, async ({ row }) => text(await run(BEDROCK_SH, ["ulang", String(row)], 240_000)));
server.tool("bedrock_screenshot", "Foto layar Bedrock tes (1280x720).", {}, async () => photo(BEDROCK_SH, []));
server.tool("bedrock_screen_state", "Nama layar Bedrock sekarang: menu, daftar, muat, jeda, chat, dunia, lain.", {},
  async () => text(await run(BEDROCK_SH, ["tahap"])));
server.tool("bedrock_command", "Jalankan perintah chat berurutan di Bedrock.", { commands: z.array(z.string()).min(1) },
  async ({ commands }) => text(await run(BEDROCK_SH, ["perintah", ...commands], 180_000)));
server.tool("bedrock_click", "Klik di layar Bedrock (piksel 1280x720).", { x: z.number().int(), y: z.number().int(), button },
  async ({ x, y, button: b }) => text(await run(BEDROCK_SH, ["klik", String(x), String(y), buttonCode(b)])));
server.tool("bedrock_keys", "Tekan tombol berurutan di Bedrock.", { keys: z.array(z.string()).min(1) },
  async ({ keys }) => text(await run(BEDROCK_SH, ["tombol", ...keys])));
server.tool("bedrock_type", "Ketik teks di Bedrock.", { text: z.string() },
  async ({ text: value }) => text(await run(BEDROCK_SH, ["ketik", value])));
server.tool("bedrock_log", "Baris terakhir log konten Bedrock (terisi setelah keluar world).", { lines: z.number().int().default(30) },
  async ({ lines }) => text(await run(BEDROCK_SH, ["log", String(lines)])));

await server.connect(new StdioServerTransport());
