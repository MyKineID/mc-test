# Menunggu layar tes tenang, dibaca langsung dari grim.
#   layar.py diam MAKS LAMA   tunggu sampai layar tidak berubah selama LAMA detik (paling lama MAKS); keluar 1 kalau waktu habis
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


if __name__ == "__main__" and sys.argv[1] == "diam":
    sys.exit(diam(float(sys.argv[2]), float(sys.argv[3])))
