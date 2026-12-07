#!/usr/bin/env python3
"""Crea piccoli programmi di prova (scritti da noi, nessun gioco commerciale) per verificare
in CI che ogni emulatore console si avvii: ognuno colora lo schermo e resta in attesa.
Uso: make_console_test_roms.py <cartella>"""
import os, struct, sys

out = sys.argv[1]
os.makedirs(out, exist_ok=True)
def write(name, data):
    with open(os.path.join(out, name), "wb") as f: f.write(data)

# NES (iNES, mapper 0): sfondo azzurro.
prg = bytearray(16384)
code = bytes([0x78, 0xD8, 0xA2, 0x40, 0x8E, 0x17, 0x40,
              0x2C, 0x02, 0x20, 0x10, 0xFB, 0x2C, 0x02, 0x20, 0x10, 0xFB,
              0xA9, 0x3F, 0x8D, 0x06, 0x20, 0xA9, 0x00, 0x8D, 0x06, 0x20, 0xA9, 0x2C, 0x8D, 0x07, 0x20,
              0xA9, 0x00, 0x8D, 0x06, 0x20, 0x8D, 0x06, 0x20, 0xA9, 0x0A, 0x8D, 0x01, 0x20])
prg[0:len(code)] = code
loop = 0xC000 + len(code)
prg[len(code):len(code) + 3] = bytes([0x4C, loop & 0xFF, loop >> 8])
prg[0x3FFA:0x4000] = struct.pack("<HHH", 0xC000, 0xC000, 0xC000)
write("Arcade Station Test (NES).nes", b"NES\x1a" + bytes([1, 1, 0, 0]) + bytes(8) + prg + bytes(8192))

# Super Nintendo (LoROM 32 KB): sfondo azzurro.
rom = bytearray(32768)
code = bytes([0x78, 0x18, 0xFB, 0x9C, 0x21, 0x21, 0xA9, 0xE0, 0x8D, 0x22, 0x21, 0xA9, 0x7F, 0x8D, 0x22, 0x21,
              0xA9, 0x0F, 0x8D, 0x00, 0x21, 0x80, 0xFE])
rom[0:len(code)] = code
rom[0x7FC0:0x7FD5] = b"ARCADE STATION TEST  "
rom[0x7FD5:0x7FDA] = bytes([0x20, 0x00, 0x08, 0x00, 0x01])
rom[0x7FFC:0x7FFE] = struct.pack("<H", 0x8000)
rom[0x7FEA:0x7FEC] = struct.pack("<H", 0x8000)
rom[0x7FDC:0x7FE0] = bytes([0xFF, 0xFF, 0x00, 0x00])
chk = sum(rom) & 0xFFFF
rom[0x7FDC:0x7FE0] = struct.pack("<HH", chk ^ 0xFFFF, chk)
write("Arcade Station Test (SNES).sfc", bytes(rom))

# Game Boy (32 KB): attesa infinita.
gb = bytearray(32768)
gb[0x100:0x104] = bytes([0x00, 0xC3, 0x50, 0x01])
gb[0x134:0x143] = b"ASTEST".ljust(15, b"\0")
gb[0x150:0x152] = bytes([0x18, 0xFE])
gb[0x14D] = (-(sum(gb[0x134:0x14D]) + 25)) & 0xFF
write("Arcade Station Test (GB).gb", bytes(gb))

# Game Boy Advance: sfondo blu.
gba = bytearray(1024)
gba[0:4] = struct.pack("<I", 0xEA00002E)            # b 0xC0
gba[0xA0:0xB2] = b"ASTEST\0\0\0\0\0\0AAST01"
gba[0xB2] = 0x96
gba[0xBD] = (-(sum(gba[0xA0:0xBD]) + 0x19)) & 0xFF
for i, w in enumerate([0xE3A00405, 0xE3A01C7C, 0xE1C010B0, 0xE3A00404, 0xE3A01000, 0xE1C010B0, 0xEAFFFFFE]):
    gba[0xC0 + 4 * i:0xC4 + 4 * i] = struct.pack("<I", w)
write("Arcade Station Test (GBA).gba", bytes(gba))

# Mega Drive: sfondo azzurro.
md = bytearray(0x2000)
md[0:8] = struct.pack(">II", 0x00FFFE00, 0x200)
md[0x100:0x110] = b"SEGA MEGA DRIVE "
md[0x120:0x150] = b"ARCADE STATION TEST".ljust(48)
md[0x1A0:0x1A8] = struct.pack(">II", 0, len(md) - 1)
md[0x1F0:0x1F3] = b"JUE"
code = bytes.fromhex("23FCC000000000C00004" "33FC0EE000C00000" "33FC814400C00004" "33FC870000C00004" "60FE")
md[0x200:0x200 + len(code)] = code
write("Arcade Station Test (MD).md", bytes(md))

# Master System e Game Gear: attesa infinita.
sms = bytearray(32768)
sms[0:3] = bytes([0xF3, 0x18, 0xFE])
sms[0x7FF0:0x7FF8] = b"TMR SEGA"
write("Arcade Station Test (SMS).sms", bytes(sms))
write("Arcade Station Test (GG).gg", bytes(sms))

# Nintendo 64 (big endian .z64, 1 MB): attesa infinita all'indirizzo di avvio.
n64 = bytearray(1024 * 1024)
n64[0:4] = bytes([0x80, 0x37, 0x12, 0x40])
n64[8:12] = struct.pack(">I", 0x80000400)
n64[0x20:0x34] = b"ARCADE STATION TEST".ljust(20)
n64[0x3B:0x3F] = b"NAST"
n64[0x1000:0x1008] = struct.pack(">II", 0x08000100, 0)
write("Arcade Station Test (N64).z64", bytes(n64))

# PlayStation: disco di prova (dati vuoti) per verificare l'apertura di .cue/.bin.
write("Arcade Station Test (PS1).bin", bytes(2352 * 300))
with open(os.path.join(out, "Arcade Station Test (PS1).cue"), "w") as f:
    f.write('FILE "Arcade Station Test (PS1).bin" BINARY\n  TRACK 01 MODE2/2352\n    INDEX 01 00:00:00\n')
print("programmi di prova console creati in", out)
