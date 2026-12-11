#!/usr/bin/env python3
"""List or dump files in a Godot 4 .pck (modChad tooling). pcklist.py <pck> [substr...] [--dump]"""
import struct, sys
def entries(fn):
    f = open(fn, 'rb'); assert f.read(4) == b'GDPC'
    ver, _, _, _ = struct.unpack('<4I', f.read(16)); flags, base = struct.unpack('<IQ', f.read(12))
    if ver >= 3: f.seek(struct.unpack('<Q', f.read(8))[0])
    else: f.read(64)
    n, = struct.unpack('<I', f.read(4)); out = []
    for _ in range(n):
        l, = struct.unpack('<I', f.read(4)); p = f.read(l).rstrip(b'\0').decode()
        off, size = struct.unpack('<QQ', f.read(16)); f.read(16); fl, = struct.unpack('<I', f.read(4))
        out.append((p, base + off if flags & 2 else off, size, fl))
    return f, out
if __name__ == "__main__":
    args = [a for a in sys.argv[2:] if a != "--dump"]; dump = "--dump" in sys.argv
    f, e = entries(sys.argv[1])
    for p, o, s, fl in e:
        if args and not any(k in p for k in args): continue
        if dump:
            f.seek(o); print("=====", p); print(f.read(s).decode(errors="replace"))
        else: print(s, p)
