#!/usr/bin/env python3
"""Genera il catalogo giochi di ARCADE STATION da database open source.

Fonti (fissate per riproducibilità, scaricate in fase di build):
  - FinalBurn Neo DAT (arcade)                 libretro/FBNeo
  - MAME 2003-Plus XML (+ storia dei giochi)   libretro/mame2003-plus-libretro
  - catver.ini (generi)                        libretro/mame2003-plus-libretro
  - history.dat (descrizioni, arcade-history.com; uso non commerciale)
  - Commodore 64 .rdb (nomi + CRC)             libretro/libretro-database

Uscita: un JSON compresso (deflate raw) letto dall'app con NSData.decompressed(using: .zlib),
disponibile da macOS 10.15.
Uso: gen_catalog.py <cartella_sorgenti> <file_uscita>
"""
import json, re, struct, sys, zlib
import xml.etree.ElementTree as ET

SRC, OUT = sys.argv[1], sys.argv[2]

# ---------------------------------------------------------------- generi
def load_catver(path):
    cats = {}
    for line in open(path, encoding="latin-1"):
        m = re.match(r"^([a-z0-9_]+)=(.+)$", line.strip())
        if m:
            cats[m.group(1)] = m.group(2).replace("* Mature *", "").strip()
    return cats

def map_genre(cat):
    """catver -> generi di ARCADE STATION (fighting, beatEmUp, platform, racing,
    shooter, sports, puzzle, classic)."""
    if not cat:
        return "classic"
    main, _, sub = cat.partition(" / ")
    main, sub = main.strip(), sub.strip()
    if main == "Fighter":
        return "fighting" if sub.startswith("Versus") or sub == "3D" else "beatEmUp"
    if main == "Platform":
        return "shooter" if sub.startswith("Shooter") else "platform"
    if main == "Shooter":
        return "shooter"
    if main == "Driving":
        return "racing"
    if main == "Sports":
        return "sports"
    if main in ("Puzzle", "Quiz"):
        return "puzzle"
    return "classic"

# ------------------------------------------------------------ dat arcade
def first_paragraph(text, limit=420):
    if not text:
        return ""
    lines = [l.strip() for l in text.strip().splitlines()]
    # salta intestazioni tipo "Street Fighter II (c) 1991 Capcom." e righe vuote iniziali
    body, para = [], []
    for l in lines:
        if not l:
            if para:
                body.append(" ".join(para)); para = []
            continue
        if l.startswith("- ") and l.endswith(" -"):
            break  # inizio sezioni TRIVIA / TECHNICAL ecc.
        para.append(l)
    if para:
        body.append(" ".join(para))
    body = [b for b in body if not re.match(r"^.{0,120}\(c\)\s*(\d{2}/)*\d{4}", b)] or body
    txt = body[0] if body else ""
    return (txt[: limit - 1] + "…") if len(txt) > limit else txt

def load_history(path):
    """history.dat: blocchi $info=nome1,nome2,... $bio ... $end"""
    out, names, buf, inbio = {}, [], [], False
    for line in open(path, encoding="latin-1"):
        line = line.rstrip("\n")
        if line.startswith("$info="):
            names = [n for n in line[6:].split(",") if n]; buf = []; inbio = False
        elif line.startswith("$bio"):
            inbio = True
        elif line.startswith("$end"):
            text = first_paragraph("\n".join(buf))
            if text:
                for n in names: out.setdefault(n, text)
            names, buf, inbio = [], [], False
        elif inbio:
            buf.append(line)
    return out

def parse_dat(path, catver, history):
    games = []
    for _, el in ET.iterparse(path, events=("end",)):
        if el.tag != "game":
            continue
        g = el.attrib
        roms = []
        for r in el.findall("rom"):
            if r.get("status") == "nodump" or not r.get("crc"):
                continue
            roms.append([int(r.get("crc"), 16), int(r.get("size", "0")), r.get("name"),
                         1 if r.get("merge") else 0])
        is_bios = g.get("isbios") == "yes" or g.get("runnable") == "no"
        name = g["name"]
        parent = g.get("cloneof")
        entry = {
            "n": name,
            "t": (el.findtext("description") or name).strip(),
            "y": (el.findtext("year") or "").strip(),
            "m": (el.findtext("manufacturer") or "").strip(),
            "g": map_genre(catver.get(name) or catver.get(parent or "")),
            "r": roms,
        }
        if parent: entry["c"] = parent
        if g.get("romof"): entry["o"] = g["romof"]
        if is_bios: entry["b"] = 1
        h = history.get(name) or history.get(parent or "")
        if h: entry["h"] = h
        games.append(entry)
        el.clear()
    return games

# ------------------------------------------------------------ rdb C64
def msgpack_iter(data, pos):
    """Lettore msgpack minimo, sufficiente per i file .rdb di libretro."""
    def read(p):
        b = data[p]; p += 1
        if b <= 0x7f: return b, p
        if 0x80 <= b <= 0x8f: return read_map(p, b & 0x0f)
        if 0xa0 <= b <= 0xbf: n = b & 0x1f; return data[p:p+n].decode("utf-8", "replace"), p + n
        if b == 0xc0: return None, p
        if b in (0xc4, 0xd9): n = data[p]; p += 1; v = data[p:p+n]; return (v if b == 0xc4 else v.decode("utf-8","replace")), p + n
        if b in (0xc5, 0xda): n = struct.unpack(">H", data[p:p+2])[0]; p += 2; v = data[p:p+n]; return (v if b == 0xc5 else v.decode("utf-8","replace")), p + n
        if b in (0xc6, 0xdb): n = struct.unpack(">I", data[p:p+4])[0]; p += 4; v = data[p:p+n]; return (v if b == 0xc6 else v.decode("utf-8","replace")), p + n
        if b == 0xcc: return data[p], p + 1
        if b == 0xcd: return struct.unpack(">H", data[p:p+2])[0], p + 2
        if b == 0xce: return struct.unpack(">I", data[p:p+4])[0], p + 4
        if b == 0xcf: return struct.unpack(">Q", data[p:p+8])[0], p + 8
        if b == 0xde: n = struct.unpack(">H", data[p:p+2])[0]; return read_map(p + 2, n)
        raise ValueError("msgpack: tipo 0x%02x non gestito a %d" % (b, p - 1))
    def read_map(p, n):
        d = {}
        for _ in range(n):
            k, p = read(p); v, p = read(p); d[k] = v
        return d, p
    while pos < len(data) and data[pos] != 0xc0:
        item, pos = read(pos)
        yield item

def parse_c64(path):
    data = open(path, "rb").read()
    assert data[:7] == b"RARCHDB", "rdb non valido"
    out = {}
    for item in msgpack_iter(data, 16):
        if not isinstance(item, dict) or "crc" not in item or "name" not in item:
            continue
        crc = struct.unpack(">I", item["crc"])[0]
        out.setdefault(crc, item["name"])
    return [[crc, name] for crc, name in out.items()]

# ------------------------------------------------------------------ main
def main():
    catver = load_catver(f"{SRC}/catver.ini")
    history = load_history(f"{SRC}/history.dat")
    catalog = {
        "version": 1,
        "fbneo": parse_dat(f"{SRC}/fbneo.dat", catver, history=history),
        "mame2003plus": parse_dat(f"{SRC}/mame2003-plus.xml", catver, history=history),
        "c64": parse_c64(f"{SRC}/c64.rdb"),
    }
    raw = json.dumps(catalog, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    comp = zlib.compressobj(9, zlib.DEFLATED, -15)
    packed = comp.compress(raw) + comp.flush()
    open(OUT, "wb").write(packed)
    print(f"fbneo={len(catalog['fbneo'])} mame2003plus={len(catalog['mame2003plus'])} c64={len(catalog['c64'])} "
          f"json={len(raw)/1e6:.1f}MB compresso={len(packed)/1e6:.1f}MB")

if __name__ == "__main__":
    main()
