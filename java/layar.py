# Membaca layar tes langsung dari grim.
#   layar.py diam MAKS LAMA   tunggu sampai layar tidak berubah selama LAMA detik (paling lama MAKS); keluar 1 kalau waktu habis
#   layar.py mati             keluar 0 kalau layar "You Died!" tampil
import subprocess
import sys
import time

AMBANG = 1.5  # beda rata-rata per kanal (0-255); kursor yang berkedip ada di bawah angka ini


def contoh():
    data = subprocess.run(["grim", "-o", "HEADLESS-1", "-s", "0.125", "-t", "ppm", "-"], capture_output=True, check=True).stdout
    return data.split(b"\n", 3)[3]


def beda(a, b):
    return sum(abs(x - y) for x, y in zip(a, b)) / max(len(a), 1)


def diam(maks, lama):
    mulai = time.time()
    lalu, tenang = contoh(), time.time()
    while time.time() - mulai < maks:
        time.sleep(0.1)
        kini = contoh()
        if beda(kini, lalu) > AMBANG:
            tenang = time.time()
        lalu = kini
        if time.time() - tenang >= lama:
            print(f"{time.time() - mulai:.1f}")
            return 0
    return 1


def rata(data, w, x0, y0, x1, y1):
    """Rata-rata warna kotak (x0, y0)-(x1, y1) di gambar ppm selebar w."""
    total, n = [0, 0, 0], 0
    for y in range(y0, y1):
        for x in range(x0, x1):
            i = (y * w + x) * 3
            for c in range(3):
                total[c] += data[i + c]
            n += 1
    return [t / n for t in total]


def mati():
    """Layar mati: tombol Respawn dan Title Screen abu-abu netral selebar penuh di tengah (y 330-356 dan 378-404 pada layar
    1280x720, skala GUI 2), di atas lapisan merah yang membuat latar lebih merah daripada hijau, siang atau malam.
    Nether juga kemerahan, tapi di sana tidak ada kotak abu-abu netral di tempat tombol itu."""
    raw = subprocess.run(["grim", "-o", "HEADLESS-1", "-s", "0.25", "-t", "ppm", "-"], capture_output=True, check=True).stdout
    _, size, _, data = raw.split(b"\n", 3)
    w = int(size.split()[0])

    def netral(warna):
        return max(warna) - min(warna) < 12 and 70 < sum(warna) / 3 < 180

    tombol = all(netral(rata(data, w, x0, y0, x1, y0 + 6)) for y0 in (83, 95) for x0, x1 in ((115, 150), (150, 170), (170, 205)))
    atas = rata(data, w, 115, 60, 205, 75)
    return tombol and atas[0] > atas[1] + 15


if __name__ == "__main__" and sys.argv[1] == "diam":
    sys.exit(diam(float(sys.argv[2]), float(sys.argv[3])))
if __name__ == "__main__" and sys.argv[1] == "mati":
    sys.exit(0 if mati() else 1)
