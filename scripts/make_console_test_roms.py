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

# PlayStation: disco di prova con file system ISO9660 (SYSTEM.CNF + un piccolo PSX.EXE in attesa infinita),
# settori MODE2/2352 come un .bin vero.
def both16(v): return struct.pack("<H", v) + struct.pack(">H", v)
def both32(v): return struct.pack("<I", v) + struct.pack(">I", v)
def dirrec(name, lba, size, isdir):
    n = len(name)
    rec = bytes([0, 0]) + both32(lba) + both32(size) + bytes([126, 1, 1, 0, 0, 0, 0]) + bytes([2 if isdir else 0, 0, 0]) \
          + both16(1) + bytes([n]) + name
    if len(rec) % 2: rec += b"\0"
    return bytes([len(rec)]) + rec[1:]
exe = bytearray(2048 * 2)
exe[0:8] = b"PS-X EXE"
exe[0x10:0x14] = struct.pack("<I", 0x80010000)         # pc0
exe[0x18:0x20] = struct.pack("<II", 0x80010000, 2048)  # indirizzo e dimensione del codice
exe[0x30:0x34] = struct.pack("<I", 0x801FFF00)         # stack
exe[0x4C:0x4C + 26] = b"Sony Computer Entertainment"[:26]
exe[2048:2056] = struct.pack("<II", 0x08004000, 0)     # j 0x80010000 ; nop
cnf = b"BOOT = cdrom:\\PSX.EXE;1\r\nTCB = 4\r\nEVENT = 10\r\nSTACK = 801FFF00\r\n"
ROOT, CNF, EXE, TOTAL = 20, 21, 22, 300
root = dirrec(b"\0", ROOT, 2048, True) + dirrec(b"\1", ROOT, 2048, True) \
     + dirrec(b"PSX.EXE;1", EXE, len(exe), False) + dirrec(b"SYSTEM.CNF;1", CNF, len(cnf), False)
pvd = bytearray(2048)
pvd[0:7] = b"\x01CD001\x01"
pvd[8:40] = b"PLAYSTATION".ljust(32)
pvd[40:72] = b"ARCADE_STATION_TEST".ljust(32)
pvd[80:88] = both32(TOTAL)
pvd[120:124] = both16(1); pvd[124:128] = both16(1); pvd[128:132] = both16(2048)
pvd[132:140] = both32(10)
pvd[140:144] = struct.pack("<I", 18); pvd[148:152] = struct.pack(">I", 19)
pvd[156:190] = dirrec(b"\0", ROOT, 2048, True)
pvd[881] = 1
term = bytearray(2048); term[0:7] = b"\xffCD001\x01"
sectors = [bytes(2048)] * TOTAL
sectors[16] = bytes(pvd); sectors[17] = bytes(term)
sectors[18] = (bytes([1, 0]) + struct.pack("<I", ROOT) + struct.pack("<H", 1) + b"\0\0").ljust(2048, b"\0")
sectors[19] = (bytes([1, 0]) + struct.pack(">I", ROOT) + struct.pack(">H", 1) + b"\0\0").ljust(2048, b"\0")
sectors[ROOT] = root.ljust(2048, b"\0")
sectors[CNF] = cnf.ljust(2048, b"\0")
sectors[EXE] = bytes(exe[:2048]); sectors[EXE + 1] = bytes(exe[2048:])
def bcd(v): return ((v // 10) << 4) | (v % 10)
raw = bytearray()
for lba, data in enumerate(sectors):
    a = lba + 150
    raw += b"\x00" + b"\xff" * 10 + b"\x00" + bytes([bcd(a // 4500), bcd(a // 75 % 60), bcd(a % 75), 2])
    raw += bytes([0, 0, 8, 0, 0, 0, 8, 0]) + data + bytes(280)
write("Arcade Station Test (PS1).bin", bytes(raw))
with open(os.path.join(out, "Arcade Station Test (PS1).cue"), "w") as f:
    f.write('FILE "Arcade Station Test (PS1).bin" BINARY\n  TRACK 01 MODE2/2352\n    INDEX 01 00:00:00\n')
print("programmi di prova console creati in", out)
