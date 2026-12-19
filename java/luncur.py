# Menyusun perintah java untuk Minecraft Java dari file yang sudah diunduh Prism Launcher, tanpa Prism.
# Prism tidak bisa dibuka dua kali (perintah kedua diteruskan ke Prism di desktop pemilik) dan mode offline-nya
# butuh akun Microsoft, jadi client tes dijalankan langsung dengan nama offline.
#   python3 luncur.py VERSI NAMA GAMEDIR [ALAMAT_SERVER]
# Mencetak argumen dipisah NUL, siap dibaca `xargs -0` / `mapfile -d ''`.
import hashlib
import json
import os
import sys
import uuid

PRISM = os.path.expanduser(os.environ.get("PRISM_DIR", "~/.local/share/PrismLauncher"))


def jar_path(name):
    parts = name.split(":")
    group, artifact, version = parts[:3]
    classifier = "-" + parts[3] if len(parts) > 3 else ""
    return os.path.join(PRISM, "libraries", *group.split("."), artifact, version, f"{artifact}-{version}{classifier}.jar")


def for_linux(library):
    rules = library.get("rules")
    if not rules:
        return True
    # Native netty untuk aarch64 ikut aturan "linux" juga; mesin ini x86_64.
    if library["name"].endswith("aarch_64"):
        return False
    return any(rule.get("action") == "allow" and rule.get("os", {}).get("name") == "linux" for rule in rules)


def main():
    version, name, game_dir = sys.argv[1:4]
    server = sys.argv[4] if len(sys.argv) > 4 else ""
    meta = json.load(open(os.path.join(PRISM, "meta", "net.minecraft", f"{version}.json")))
    lwjgl_version = next(r["suggests"] for r in meta["requires"] if r["uid"] == "org.lwjgl3")
    lwjgl = json.load(open(os.path.join(PRISM, "meta", "org.lwjgl3", f"{lwjgl_version}.json")))
    jars = [jar_path(lib["name"]) for lib in lwjgl["libraries"] + meta["libraries"] if for_linux(lib)]
    jars.append(jar_path(meta["mainJar"]["name"]))
    missing = [jar for jar in jars if not os.path.exists(jar)]
    if missing:
        sys.exit(f"{len(missing)} file belum diunduh Prism, buka versi {version} sekali di Prism dulu: {missing[0]}")
    # UUID offline sama dengan UUID.nameUUIDFromBytes("OfflinePlayer:" + nama) yang dihitung server offline-mode.
    digest = bytearray(hashlib.md5(("OfflinePlayer:" + name).encode()).digest())
    digest[6] = digest[6] & 0x0F | 0x30
    digest[8] = digest[8] & 0x3F | 0x80
    offline = uuid.UUID(bytes=bytes(digest)).hex
    # Heap kecil dan SerialGC: bot tidak butuh jeda GC pendek, dan SerialGC mengembalikan heap yang tidak terpakai ke sistem.
    heap = os.environ.get("MC_JAVA_XMX", "1G")
    args = ["-Xms256M", f"-Xmx{heap}", "-XX:+UseSerialGC", "-XX:MinHeapFreeRatio=10", "-XX:MaxHeapFreeRatio=30", "-cp", ":".join(jars), meta["mainClass"],
            "--username", name, "--version", version, "--gameDir", game_dir,
            "--assetsDir", os.path.join(PRISM, "assets"), "--assetIndex", meta["assetIndex"]["id"],
            "--uuid", offline, "--accessToken", "0", "--versionType", "release",
            "--width", "1280", "--height", "720"]
    if server:
        args += ["--quickPlayMultiplayer", server]
    sys.stdout.write("\0".join(args))


main()
