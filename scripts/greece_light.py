#!/usr/bin/env python3
"""Draws the soft edge of the light that lies on Greece on the map (ArgolisGuide/Resources/greece.json).

The line below was traced by hand for this app: the land border with Albania, North Macedonia,
Bulgaria and Turkey, then the open sea around the islands. It is good to a few kilometres, which is
enough for an edge that fades over 75 km. It is not a survey and shows no maritime claim.

The script turns it into rings, one for each step of the fade: the map outside each ring is darkened
a little, so the steps add up. Run it again after changing the line or the steps:

    python3 scripts/greece_light.py
"""
import json
import math
import os

# Latitude, longitude.
LINE = [
    # Albania, from the strait of Corfu to Lake Prespa
    (39.69, 20.03), (39.65, 20.17), (39.69, 20.28), (39.80, 20.32), (39.82, 20.41), (39.91, 20.33), (39.99, 20.31),
    (40.07, 20.42), (40.06, 20.62), (40.11, 20.68), (40.25, 20.68), (40.43, 20.79), (40.47, 20.95), (40.57, 21.02),
    (40.66, 21.06), (40.76, 21.04), (40.86, 20.98),
    # North Macedonia, to the peak of Tumba
    (40.87, 21.15), (40.86, 21.26), (40.91, 21.42), (40.88, 21.58), (40.91, 21.77), (41.00, 21.88), (41.08, 21.91),
    (41.13, 22.05), (41.15, 22.20), (41.13, 22.35), (41.12, 22.55), (41.17, 22.70), (41.27, 22.74), (41.34, 22.94),
    # Bulgaria, to the Evros
    (41.32, 23.05), (41.39, 23.22), (41.40, 23.34), (41.38, 23.52), (41.42, 23.66), (41.45, 23.85), (41.53, 24.06),
    (41.56, 24.30), (41.53, 24.52), (41.42, 24.62), (41.42, 24.80), (41.34, 25.08), (41.25, 25.14), (41.24, 25.28),
    (41.31, 25.52), (41.32, 25.90), (41.35, 26.14), (41.43, 26.19), (41.53, 26.20), (41.61, 26.11), (41.71, 26.06),
    (41.72, 26.35),
    # Turkey, down the Evros
    (41.66, 26.45), (41.59, 26.59), (41.44, 26.64), (41.32, 26.63), (41.29, 26.50), (41.25, 26.36), (41.18, 26.32),
    (40.95, 26.35), (40.87, 26.25), (40.73, 26.04), (40.58, 25.96),
    # The sea between the islands and Anatolia
    (40.45, 25.84), (40.33, 25.62), (40.10, 25.56), (39.78, 25.72), (39.52, 26.08), (39.43, 26.32), (39.30, 26.50),
    (39.15, 26.66), (38.94, 26.66), (38.74, 26.32), (38.58, 26.24), (38.40, 26.22), (38.18, 26.18), (37.96, 26.48),
    (37.86, 27.00), (37.72, 27.08), (37.60, 27.00), (37.48, 27.05), (37.29, 27.16), (37.08, 27.12), (36.95, 27.24),
    (36.89, 27.40), (36.72, 27.34), (36.58, 27.40), (36.56, 27.62), (36.68, 27.76), (36.69, 27.90), (36.55, 27.98),
    (36.48, 28.18), (36.40, 28.32), (36.27, 28.70), (36.20, 29.20), (36.20, 29.52), (36.17, 29.65), (36.05, 29.62),
    # The open sea in the south and west
    (35.98, 28.90), (35.84, 28.15), (35.60, 27.75), (35.25, 27.30), (35.00, 26.60), (34.84, 26.15), (34.78, 25.40),
    (34.76, 24.60), (34.70, 24.10), (34.80, 23.80), (35.10, 23.35), (35.60, 23.30), (35.80, 23.10), (36.10, 22.75),
    (36.28, 22.45), (36.45, 22.00), (36.60, 21.60), (36.95, 21.45), (37.22, 20.95), (37.60, 20.72), (37.82, 20.50),
    (38.15, 20.25), (38.55, 20.30), (39.05, 19.98), (39.35, 19.72), (39.65, 19.55), (39.82, 19.30), (39.95, 19.45),
    (39.93, 19.70), (39.86, 19.93), (39.78, 20.02),
]
FADE = 75.0  # kilometres outside the line over which the map darkens
COUNT = 16  # steps of the fade: fewer of them show as bands on the sea
# Where each step falls: close together at the border, so the country stands out, then wider apart.
STEPS = [FADE * ((n + 0.5) / COUNT) ** 1.7 for n in range(COUNT)]
SMOOTH = 4.0  # kilometres over which the corners of the line are rounded
CELL = 3.0  # kilometres between the points where the distance to the line is measured
LEEWAY = 1.0  # kilometres a ring may stray when points are left out

MID = 38.5
KM = 111.2
target = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ArgolisGuide", "Resources", "greece.json")


def flat(point):
    return (point[1] * KM * math.cos(math.radians(MID)), point[0] * KM)


def globe(x, y):
    return [round(y / KM, 3), round(x / (KM * math.cos(math.radians(MID))), 3)]


def distance(x, y, line):
    """Kilometres to the line, negative inside it."""
    best, inside = 1e18, False
    for (ax, ay), (bx, by) in zip(line, line[1:] + line[:1]):
        dx, dy = bx - ax, by - ay
        t = max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
        best = min(best, (x - ax - t * dx) ** 2 + (y - ay - t * dy) ** 2)
        if (ay > y) != (by > y) and x < ax + (y - ay) * dx / dy:
            inside = not inside
    return -math.sqrt(best) if inside else math.sqrt(best)


def blurred(field):
    reach = int(2.5 * SMOOTH / CELL)
    weights = [math.exp(-0.5 * (k * CELL / SMOOTH) ** 2) for k in range(-reach, reach + 1)]
    total = sum(weights)

    def along(rows):
        last = len(rows[0]) - 1
        return [[sum(w * row[max(0, min(last, i + k - reach))] for k, w in enumerate(weights)) / total
                 for i in range(last + 1)] for row in rows]
    return [list(c) for c in zip(*along([list(c) for c in zip(*along(field))]))]


def rings(field, level, x0, y0):
    """Marching squares: the closed lines where the field crosses the level."""
    def cut(a, b):
        (i, j), (k, m) = a, b
        u, v = field[j][i], field[m][k]
        t = (level - u) / (v - u)
        return (x0 + (i + (k - i) * t) * CELL, y0 + (j + (m - j) * t) * CELL)

    following = {}
    for j in range(len(field) - 1):
        for i in range(len(field[0]) - 1):
            corners = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            low = [field[b][a] < level for a, b in corners]
            out, back = [], []
            for n in range(4):
                a, b = corners[n], corners[(n + 1) % 4]
                if low[n] != low[(n + 1) % 4]:
                    (out if low[n] else back).append((tuple(sorted((a, b))), cut(a, b)))
            for (start, p), (end, _) in zip(back, out):
                following[start] = (end, p)
    found = []
    while following:
        first = key = next(iter(following))
        ring = []
        while key in following:
            key, p = following.pop(key)
            ring.append(p)
        if key == first and len(ring) > 8:
            found.append(ring)
    return found


def thinned(points):
    if len(points) < 3:
        return points
    (ax, ay), (bx, by) = points[0], points[-1]
    length = math.hypot(bx - ax, by - ay) or 1e-9
    far, at = max((abs((bx - ax) * (ay - y) - (ax - x) * (by - ay)) / length, n) for n, (x, y) in enumerate(points[1:-1], 1))
    return thinned(points[:at + 1])[:-1] + thinned(points[at:]) if far > LEEWAY else [points[0], points[-1]]


line = [flat(p) for p in LINE]
margin = STEPS[-1] + 40
x0, y0 = min(x for x, _ in line) - margin, min(y for _, y in line) - margin
columns = int((max(x for x, _ in line) + margin - x0) / CELL) + 1
rows = int((max(y for _, y in line) + margin - y0) / CELL) + 1
field = blurred([[distance(x0 + i * CELL, y0 + j * CELL, line) for i in range(columns)] for j in range(rows)])
steps = []
for step in STEPS:
    kept = []
    for ring in rings(field, step, x0, y0):
        half = len(ring) // 2
        kept.append([globe(x, y) for x, y in thinned(ring[:half + 1])[:-1] + thinned(ring[half:] + ring[:1])[:-1]])
    steps.append(kept)
with open(target, "w") as file:
    json.dump({"note": "The light on Greece on the map, one set of rings for each step of its fading edge. Made by scripts/greece_light.py.",
               "steps": steps}, file, separators=(",", ":"))
    file.write("\n")
print("rings", [len(s) for s in steps], "points", [sum(map(len, s)) for s in steps], os.path.getsize(target), "bytes")
