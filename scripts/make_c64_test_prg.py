#!/usr/bin/env python3
"""Crea un piccolo programma BASIC per Commodore 64 (.prg) per verificare il core VICE:
10 PRINT "ARCADE STATION C64 OK"
20 GOTO 10
"""
import sys

def line(addr, number, body):
    data = number.to_bytes(2, "little") + body + b"\x00"
    nxt = addr + 2 + len(data)
    return nxt.to_bytes(2, "little") + data, nxt

PRINT, GOTO = b"\x99", b"\x89"
addr = 0x0801
l1, addr = line(addr, 10, PRINT + b' "ARCADE STATION C64 OK"')
l2, addr = line(addr, 20, GOTO + b"10")
prg = (0x0801).to_bytes(2, "little") + l1 + l2 + b"\x00\x00"
open(sys.argv[1], "wb").write(prg)
print(f"creato {sys.argv[1]} ({len(prg)} byte)")
