# Membaca layar tes langsung dari grim (17 ms per gambar) supaya layar.sh menunggu sesuai keadaan, bukan sleep tetap.
#   lihat.py tahap                 nama layar sekarang: menu, daftar, muat, jeda, chat, dunia, lain
#   lihat.py tunggu TAHAP MAKS     tunggu sampai layar itu tampil (dua gambar berturut), paling lama MAKS detik
#   lihat.py diam MAKS LAMA        tunggu sampai layar tidak berubah selama LAMA detik (paling lama MAKS)
#   lihat.py berubah MAKS          tunggu sampai layar berbeda dari saat dipanggil
#   lihat.py warna X Y             rata-rata warna 5x5 di titik itu
# Mencetak detik yang dipakai; keluar 1 kalau waktu habis.
# Ciri tahap diukur dari rekaman keluar-masuk world di layar 1280x720 (HUD tampil, skala GUI 100%).
import subprocess, sys, time

AMBANG = 1.5  # beda rata-rata per kanal (0-255); kursor dan awan bergerak di bawah angka ini


def ambil(langkah=16):
    data = subprocess.run(["grim", "-o", "HEADLESS-1", "-t", "ppm", "-"], capture_output=True, check=True).stdout
    _, ukuran, _, isi = data.split(b"\n", 3)
    w, h = map(int, ukuran.split())
    baris = [isi[y * w * 3:(y + 1) * w * 3] for y in range(0, h, langkah)]
    return w, h, isi, b"".join(r[c::langkah * 3] for r in baris for c in range(3))


def contoh():
    return ambil()[3]


def beda(a, b):
    return sum(abs(x - y) for x, y in zip(a, b)) / len(a)


def warna(isi, w, x, y):
    px = [isi[((y + dy) * w + x + dx) * 3:][:3] for dy in range(-2, 3) for dx in range(-2, 3)]
    return [round(sum(p[i] for p in px) / len(px)) for i in range(3)]


def netral(c, rendah, tinggi):
    return max(c) - min(c) <= 6 and rendah <= c[0] <= tinggi


def tahap():
    w, _, isi, _ = ambil()
    c = lambda x, y: warna(isi, w, x, y)
    r, g, b = c(520, 350)  # bagian tombol Play yang hijau polos; di tengah ada tulisan putih
    if g > 110 and r < 70 and b < 40: return "menu"
    if min(c(400, 12)) > 215:  # bilah judul PLAY
        # Baris world masih memudar sekitar 0,6 dtk setelah bilah tampil; klik di saat itu tidak kena.
        # Baris siap ~72, lebih terang ~103 kalau kursor di atasnya; masih memudar di bawah 50.
        return "daftar" if netral(c(500, 214), 62, 120) else "daftar-pudar"
    if netral(c(400, 287), 185, 215) and max(c(640, 400)) < 40: return "muat"
    r, g, b = c(376, 272)
    if g > 100 and r < 80 and b < 50 and netral(c(376, 468), 135, 185): return "jeda"  # Resume hijau, Save & Quit abu
    t = lambda x, y: list(isi[(y * w + x) * 3:][:3])
    # Kolom ketik chat: garis tepi putih murni di y 666 lalu abu (70,68,70) di y 668. Rata-rata abu di bawah layar tidak cukup,
    # lantai stone bricks punya abu yang sama dan perintah sempat terketik ke game. Dicek sebelum hotbar karena hotbar bergeser
    # saat offhand terisi.
    if all(t(x, 666) == [255, 255, 255] and t(x, 668) == [70, 68, 70] for x in (300, 640, 1100)): return "chat"
    # Bingkai kiri hotbar cuma 2 piksel (abu 147 lalu abu ~93-112) dengan tepi bawah hitam; rata-rata 5x5 ikut kena rumput.
    if netral(t(460, 695), 135, 160) and netral(t(462, 695), 80, 120) and max(t(470, 716)) < 12: return "dunia"
    return "lain"


def tunggu(nama, maks):
    mulai = time.time(); kena = 0
    while time.time() - mulai < maks:
        kena = kena + 1 if tahap() == nama else 0
        if kena >= 2: return time.time() - mulai
        time.sleep(0.04)
    return None


def diam(maks, lama):
    mulai = time.time(); akhir = mulai + maks; lalu = contoh(); tenang = time.time()
    while time.time() < akhir:
        time.sleep(0.1)
        kini = contoh()
        if beda(kini, lalu) > AMBANG: tenang = time.time()
        elif time.time() - tenang >= lama: return time.time() - mulai
        lalu = kini
    return None


def berubah(maks):
    mulai = time.time(); awal = contoh()
    while time.time() - mulai < maks:
        time.sleep(0.05)
        if beda(contoh(), awal) > AMBANG * 4: return time.time() - mulai
    return None


perintah = sys.argv[1]
if perintah == "tahap":
    print(tahap()); sys.exit(0)
if perintah == "warna":
    w, _, isi, _ = ambil()
    print(*warna(isi, w, int(sys.argv[2]), int(sys.argv[3]))); sys.exit(0)
if perintah == "tunggu":
    hasil = tunggu(sys.argv[2], float(sys.argv[3]))
elif perintah == "diam":
    hasil = diam(float(sys.argv[2]), float(sys.argv[3]))
else:
    hasil = berubah(float(sys.argv[2]))
print("habis" if hasil is None else f"{hasil:.1f}s")
sys.exit(hasil is None)
