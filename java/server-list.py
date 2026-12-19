# Menulis servers.dat berisi satu server dengan acceptTextures=1, supaya resource pack server langsung dimuat tanpa
# layar tanya. Quick play multiplayer memakai entri daftar server yang alamatnya sama.
#   python3 server-list.py servers.dat 127.0.0.1:25565
import struct
import sys


def string(value):
    data = value.encode()
    return struct.pack(">H", len(data)) + data


def named(tag, name, payload):
    return bytes([tag]) + string(name) + payload


path, address = sys.argv[1:3]
entry = named(8, "name", string("Tes")) + named(8, "ip", string(address)) + named(1, "acceptTextures", b"\x01") + b"\x00"
servers = named(9, "servers", bytes([10]) + struct.pack(">i", 1) + entry)
with open(path, "wb") as out:
    out.write(named(10, "", servers + b"\x00"))
