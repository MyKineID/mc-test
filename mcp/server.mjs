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

function run(file, args, timeoutMs = 120_000, env = {}) {
  return new Promise((resolve) => {
    execFile(file, args, { timeout: timeoutMs, maxBuffer: 8 << 20, env: { ...process.env, ...env } }, (error, stdout, stderr) => {
      const out = `${stdout}${stderr}`.trim();
      resolve({ ok: !error, text: out || (error ? String(error.message) : "ok") });
    });
  });
}

const text = (result) => ({ content: [{ type: "text", text: result.text }], isError: !result.ok });

// Foto disimpan ke folder sementara lalu dikirim sebagai gambar, supaya agen benar-benar melihat layarnya.
async function photo(script, extra, env = {}) {
  const dir = await mkdtemp(join(tmpdir(), "mc-test-"));
  const file = join(dir, "layar.png");
  try {
    const result = await run(script, ["foto", file, ...extra], 20_000, env);
    if (!result.ok) {
      return text(result);
    }
    const data = (await readFile(file)).toString("base64");
    return { content: [{ type: "image", data, mimeType: "image/png" }] };
  } finally {
    await rm(dir, { recursive: true, force: true });
  }
}

const server = new McpServer({ name: "mc-test", version: "0.3.0" });
const region = {
  x: z.number().int().optional().describe("Kiri potongan, piksel layar 1280x720"),
  y: z.number().int().optional(),
  width: z.number().int().optional(),
  height: z.number().int().optional(),
};
const button = z.enum(["left", "right"]).default("left");
const buttonCode = (b) => (b === "right" ? "2" : "1");

// ---- Java ----
// Setiap bot punya nomor (1, 2, 3, ...) dengan layar, input, data, dan nama sendiri, jadi beberapa bot bisa main bersama
// di satu server. Nama bot 1 = MC_JAVA_NAME, bot N = nama itu + N.
const bot = z.number().int().min(1).max(32).default(1).describe("Nomor bot; bawaan 1");
const java = (args, botNumber, timeoutMs) => run(JAVA_SH, args, timeoutMs, { MC_BOT: String(botNumber) });

async function runningBots() {
  const result = await run(JAVA_SH, ["daftar"]);
  return [...result.text.matchAll(/^bot (\d+) /gm)].map((match) => Number(match[1]));
}

server.tool("java_start", "Nyalakan satu bot Minecraft Java tersembunyi (1280x720, skala GUI 2) dan masuk ke server. Selesai saat bot di dunia.",
  { bot, address: z.string().default("127.0.0.1:25565") },
  async ({ bot: number, address }) => text(await java(["mulai", address], number, 300_000)));
server.tool("java_add_bots", "Tambah beberapa bot ke server, memakai nomor yang belum terpakai (sekitar 11 dtk per bot). "
    + "Berhenti dengan pesan kalau RAM tidak cukup untuk bot berikutnya. login = langsung /login atau /register.",
  { count: z.number().int().min(1).max(8).default(1), address: z.string().default("127.0.0.1:25565"), login: z.boolean().default(false) },
  async ({ count, address, login }) => {
    const used = new Set(await runningBots());
    const numbers = [];
    for (let number = 1; numbers.length < count; number++) {
      if (!used.has(number)) {
        numbers.push(number);
      }
    }
    // Satu per satu: client yang baru mulai belum memakai RAM penuhnya, jadi pengecekan RAM bot berikutnya baru jujur
    // setelah bot sebelumnya ada di dunia.
    const results = [];
    for (const number of numbers) {
      const started = await java(["mulai", address], number, 300_000);
      if (started.ok && login) {
        const logged = await java(["akun"], number);
        results.push({ ok: logged.ok, text: `${started.text}; login: ${logged.text}` });
      } else {
        results.push(started);
      }
      if (!started.ok) {
        break;
      }
    }
    return text({ ok: results.some((result) => result.ok), text: results.map((result) => result.text).join("\n") });
  });
server.tool("java_bots", "Daftar bot Java yang sedang jalan: nomor, nama, pid.", {}, async () => text(await run(JAVA_SH, ["daftar"])));
server.tool("java_stop", "Matikan satu bot Java tes, atau semua bot dengan all.", { bot, all: z.boolean().default(false) },
  async ({ bot: number, all }) => {
    const numbers = all ? await runningBots() : [number];
    const results = await Promise.all(numbers.map((each) => java(["stop"], each)));
    return text({ ok: results.every((result) => result.ok), text: results.map((result) => result.text).join("\n") || "tidak ada bot yang jalan" });
  });
server.tool("java_login", "Login bot ke plugin login server offline-mode (daftar otomatis kalau belum). Password tiap bot disimpan lokal.", { bot },
  async ({ bot: number }) => text(await java(["akun"], number)));
server.tool("java_respawn", "Tekan Respawn kalau bot sedang di layar \"You Died!\" (di layar itu chat dan perintah tidak bisa dipakai).", { bot },
  async ({ bot: number }) => text(await java(["hidup"], number)));
server.tool("java_screenshot", "Foto layar bot, utuh atau sebagian (x, y, width, height dalam piksel 1280x720).", { bot, ...region },
  async ({ bot: number, x, y, width, height }) =>
    photo(JAVA_SH, x === undefined ? [] : [String(x), String(y), String(width), String(height)], { MC_BOT: String(number) }));
server.tool("java_command", "Ketik perintah chat berurutan di bot, contoh [\"/menu\"]. Chat biasa juga bisa (tanpa garis miring).",
  { bot, commands: z.array(z.string()).min(1) },
  async ({ bot: number, commands }) => text(await java(["perintah", ...commands], number)));
server.tool("java_type", "Ketik teks apa adanya di bot (layar input harus sudah terbuka).", { bot, text: z.string() },
  async ({ bot: number, text: value }) => text(await java(["ketik", value], number)));
server.tool("java_keys", "Tekan tombol berurutan di bot: esc, e, t, enter, f1, f3, f5, 1-9, huruf, dsb.", { bot, keys: z.array(z.string()).min(1) },
  async ({ bot: number, keys }) => text(await java(["tombol", ...keys], number)));
server.tool("java_click", "Klik di titik layar bot (piksel 1280x720), untuk menu dan layar. Di dunia pakai java_mouse: kursor yang dipindah memutar kamera.", { bot, x: z.number().int(), y: z.number().int(), button },
  async ({ bot: number, x, y, button: b }) => text(await java(["klik", String(x), String(y), buttonCode(b)], number)));
server.tool("java_mouse", "Di dunia: tombol mouse di bidikan (tengah layar) tanpa menggerakkan kursor. left = pukul atau hancurkan, "
    + "right = pakai atau interaksi (NPC, pintu, makan). hold_ms menahan tombol (makan, menarik busur). Untuk menu pakai java_click.",
  { bot, button, hold_ms: z.number().int().min(20).max(10_000).default(60) },
  async ({ bot: number, button: b, hold_ms }) => text(await java(["tekan", buttonCode(b), String(hold_ms)], number, 30_000)));
server.tool("java_hover", "Gerakkan kursor bot ke titik layar tanpa klik (untuk tooltip).", { bot, x: z.number().int(), y: z.number().int() },
  async ({ bot: number, x, y }) => text(await java(["arah", String(x), String(y)], number)));
server.tool("java_click_slot", "Klik slot menu chest yang terbuka di bot. Slot 0 = kiri atas chest; sesudah chest: inventory pemain lalu hotbar.",
  { bot, slot: z.number().int().min(0), rows: z.number().int().min(1).max(6).default(6), button, shift: z.boolean().default(false) },
  async ({ bot: number, slot, rows, button: b, shift }) =>
    text(await java(["slot", String(slot), String(rows), buttonCode(b), ...(shift ? ["shift"] : [])], number)));
server.tool("java_hover_slot", "Arahkan kursor bot ke slot chest tanpa klik, untuk membaca tooltip.",
  { bot, slot: z.number().int().min(0), rows: z.number().int().min(1).max(6).default(6) },
  async ({ bot: number, slot, rows }) => text(await java(["tunjuk", String(slot), String(rows)], number)));
server.tool("java_wait_still", "Tunggu layar bot tenang (menu selesai terbuka, pack selesai dimuat).",
  { bot, max_seconds: z.number().default(5), quiet_seconds: z.number().default(0.5) },
  async ({ bot: number, max_seconds, quiet_seconds }) => text(await java(["diam", String(max_seconds), String(quiet_seconds)], number)));
server.tool("java_log", "Baris terakhir log client bot (termasuk chat yang diterima).", { bot, lines: z.number().int().default(30) },
  async ({ bot: number, lines }) => text(await java(["log", String(lines)], number)));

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
