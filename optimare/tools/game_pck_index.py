#!/usr/bin/env python3
"""Optimare (modChad): index the game's own .pck for game_textures.gd.
Writes build/optimare/gtex/files.txt (scenes/resources to scan, as res:// paths the game loads)
and build/optimare/gtex/script_names.json (texture file names mentioned in the game's compiled
scripts; those textures are left alone because scripts may read their pixels).
  python3 game_pck_index.py <HomeEquestria.pck> <project dir>"""
import json, os, re, struct, subprocess, sys

def entries(fn):
    f = open(fn, 'rb')
    assert f.read(4) == b'GDPC'
    ver, _, _, _ = struct.unpack('<4I', f.read(16))
    flags, base = struct.unpack('<IQ', f.read(12))
    if ver >= 3:
        f.seek(struct.unpack('<Q', f.read(8))[0])
    else:
        f.read(64)
    n, = struct.unpack('<I', f.read(4))
    out = []
    for _ in range(n):
        l, = struct.unpack('<I', f.read(4)); p = f.read(l).rstrip(b'\0').decode()
        if not p.startswith('res://'): p = 'res://' + p
        off, size = struct.unpack('<QQ', f.read(16)); f.read(16); f.read(4)
        out.append((p, base + off if flags & 2 else off, size))
    return f, out

pck, proj = sys.argv[1], sys.argv[2]
work = os.path.join(proj, 'build/optimare/gtex'); os.makedirs(work, exist_ok=True)
f, ents = entries(pck)
roots = ('res://world/', 'res://player/', 'res://assets/')
files = set()
for p, off, size in ents:
    if not p.startswith(roots): continue
    if p.endswith('.remap'):
        q = p[:-6]
        if q.rsplit('.', 1)[-1] in ('tscn', 'tres', 'scn', 'res'): files.add(q)
    elif p.endswith('.import'):
        q = p[:-7]
        if q.rsplit('.', 1)[-1].lower() in ('glb', 'gltf', 'blend', 'fbx', 'obj'): files.add(q)
    elif p.rsplit('.', 1)[-1] in ('scn', 'res'):
        files.add(p)
open(os.path.join(work, 'files.txt'), 'w').write('\n'.join(sorted(files)))
names = set(); rx = re.compile(rb'[\w\-]+\.(?:png|jpg|jpeg|webp|tga|res)', re.I)
for p, off, size in ents:
    if not p.endswith('.gdc') or p.startswith('res://mods/'): continue
    f.seek(off); data = f.read(size)
    if data[:4] == b'GDSC' and len(data) > 12:
        dsize, = struct.unpack('<I', data[8:12])
        if dsize:
            data = subprocess.run(['zstd', '-dc'], input=data[12:], capture_output=True).stdout
    for m in rx.findall(data): names.add(m.decode(errors='ignore').lower())
json.dump(sorted(names), open(os.path.join(work, 'script_names.json'), 'w'))
print('files', len(files), 'script-named textures', len(names))
