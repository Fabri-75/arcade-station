#!/usr/bin/env python3
"""Crea un piccolo programma BASIC per Commodore 64 (.prg) per verificare il core VICE:
10 PRINT "ARCADE STATION C64 OK"
20 IF PEEK(56320) AND 16 THEN 20     (attende il fuoco del joystick in porta 2)
30 PRINT "JOYSTICK OK"
40 GOTO 40
"""
import sys

def line(addr, number, body):
    data = number.to_bytes(2, "little") + body + b"\x00"
    nxt = addr + 2 + len(data)
    return nxt.to_bytes(2, "little") + data, nxt

PRINT, GOTO, IF, THEN, AND, PEEK = b"\x99", b"\x89", b"\x8b", b"\xa7", b"\xaf", b"\xc2"
addr = 0x0801
l1, addr = line(addr, 10, PRINT + b' "ARCADE STATION C64 OK"')
l2, addr = line(addr, 20, IF + PEEK + b"(56320)" + AND + b"16" + THEN + b"20")
l3, addr = line(addr, 30, PRINT + b' "JOYSTICK OK"')
l4, addr = line(addr, 40, GOTO + b"40")
prg = (0x0801).to_bytes(2, "little") + l1 + l2 + l3 + l4 + b"\x00\x00"
open(sys.argv[1], "wb").write(prg)
print(f"creato {sys.argv[1]} ({len(prg)} byte)")
