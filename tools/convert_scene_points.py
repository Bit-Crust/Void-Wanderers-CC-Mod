#!/usr/bin/env python3
"""Renames the mission points of scene files made before missions and points were separated (12/2026).

    python3 convert_scene_points.py <file or folder>...

Takes any .ini with "Void Wanderers ..." areas: what the scene editor saved, or scene definitions those were pasted into.
Files are changed in place, and converting one twice does nothing more. Positions are never touched.
A .dat of points needs no conversion: the game still reads those from VoidWanderers.rte/Scenes/Data/<Module>.rte/.
"""
import re
import sys
from pathlib import Path

GROUPS = {b"Deploy": b"Deployment", b"Enemy": b"Garrison", b"Assassinate": b"Garrison", b"Mine": b"Mining", b"Zombies": b"Devices"}
POINT_TYPES = {
    b"Vat": b"Device",
    b"Defender": b"Turret",
    b"PlayerLZ": b"Player LZ",
    b"EnemyLZ": b"Enemy LZ",
    b"PlayerUnit": b"Player Unit",
    b"AmbientEnemy": b"Ambient Enemy",
    b"Crates": b"Crate",
    b"Miners": b"Miner",
    b"MinerSentries": b"Miner Sentry",
    b"MinerLZ": b"Miner LZ",
}
AREA = re.compile(rb"(Name\s*=\s*Void Wanderers )(\w+) (\d+) ([^\r\n]*?)(?=[ \t]*\r?$)", re.M)


def rename(match):
    start, group, number, point_type = match.groups()
    return start + GROUPS.get(group, group) + b" " + number + b" " + POINT_TYPES.get(point_type, point_type)


def in_editor_order(text):
    """The editor's own files are nothing but areas, sorted by name."""
    areas = re.split(rb"(?m)^(?=\tAddArea = Area)", text)
    names = [AREA.search(area) for area in areas[1:]]
    if areas[0] or not all(names) or not text.endswith(b"\n"):
        return text
    return b"".join(sorted(areas[1:], key=lambda area: AREA.search(area).group(0)))


def convert(path):
    old = path.read_bytes()
    sets = {}
    for _, group, number, _ in AREA.findall(old):
        sets.setdefault(group, set()).add(number)

    new = AREA.sub(rename, old)
    if new == old:
        return False

    names = [match.group(0) for match in AREA.finditer(new)]
    repeated = sorted({name for name in names if names.count(name) > 1})
    if repeated:
        print(f"SKIPPED {path}: it has both old and new names for {b', '.join(repeated).decode()}")
        return False

    for number in sorted(sets.get(b"Assassinate", set()) - sets.get(b"Enemy", set())):
        print(f"CHECK {path}: Garrison set {number.decode()} has a Commander but no other units")

    path.write_bytes(in_editor_order(new))
    print(f"converted {path}")
    return True


if len(sys.argv) < 2:
    sys.exit(__doc__)

count = 0
for argument in map(Path, sys.argv[1:]):
    for path in sorted(argument.rglob("*.ini")) if argument.is_dir() else [argument]:
        count += convert(path)
print(f"{count} converted")
