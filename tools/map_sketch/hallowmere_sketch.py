"""Hallowmere main-loop sketch: the layout grid, the map and the three building plans as SVG.

Drawings for docs/superpowers/specs/2026-12-01-hallowmere-map-design.md. The layout is
assets/maps/hallowmere.json (the game reads the same file): edit it and rerun
(python tools/map_sketch/hallowmere_sketch.py) to redraw. World metres: x east, z south, the map
box -64..64 on both; 4 m tiles, row 0 = north (the lake).
"""
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "docs", "superpowers", "specs", "hallowmere-map")

# ----------------------------------------------------------------------------------------- layout
# The layout lives in assets/maps/hallowmere.json, which the game reads too.
import json

with open(os.path.join(os.path.dirname(__file__), "..", "..", "assets", "maps", "hallowmere.json"), encoding="utf-8") as _fh:
    DATA = json.load(_fh)

N = len(DATA["rows"])
CELL = DATA["cell"]
grid = [list(r) for r in DATA["rows"]]
AREAS = {k: dict(name=a["name"], short=a["short"], color=a["color"], out=a["kind"] == "outdoor", label=tuple(a["label"]))
         for k, a in DATA["areas"].items()}
# id, between, name, style, cost, world x, z, axis of the barrier ('x': runs east-west)
GATES = [(g["id"], "-".join(g["between"]), g["name"], g["style"], g["cost"], g["at"][0], g["at"][1], g["axis"])
         for g in DATA["gates"]]


def _building(b):
    d = dict(name=b["name"], at=tuple(b["at"]), size=tuple(b["size"]), color=b["color"],
             rooms=[tuple(r) for r in b["rooms"]],
             walls=[(w["from"][0], w["from"][1], w["to"][0], w["to"][1], [tuple(g) for g in w["gaps"]], w["kind"])
                    for w in b["walls"]],
             columns=[tuple(c) for c in b.get("columns", [])],
             things=[(t["kind"], *t["rect"]) for t in b.get("things", [])],
             marks=[(m["name"], m["at"][0], m["at"][1], m["kind"]) for m in b.get("marks", [])],
             doors={int(n): tuple(p) for n, p in b["doors"].items()})
    for key in ("millstones", "water"):
        if key in b:
            d[key] = [tuple(v) for v in b[key]]
    if "bridges" in b:
        d["bridges"] = [(t["kind"], *t["rect"]) for t in b["bridges"]]
    if "label_at" in b:
        d["label_at"] = {n: tuple(v) for n, v in b["label_at"].items()}
    if "wheel" in b:
        d["wheel"] = tuple(b["wheel"])
    return d


BUILDINGS = {k: _building(b) for k, b in DATA["buildings"].items()}
FUTURE = [(f["kind"], f["name"], f["at"][0], f["at"][1]) for f in DATA["later"]]  # (glyph, label, world x, z)
DEAD_ENDS = [(d["name"], d["at"][0], d["at"][1]) for d in DATA["dead_ends"]]
ROUTE = [tuple(p) for p in DATA["route"]]


def grid_cells(d):
    """Positions of a patterned dressing item (rows of graves, orchard trees): a step grid over its
    rect, x and z ends excluded, minus the skipped spots. The game expands it the same way."""
    x0, z0, x1, z1 = d["rect"]
    sx, sz = d["step"]
    skip = {tuple(p) for p in d.get("skip", [])}
    out = []
    z = z0
    while z < z1:
        x = x0
        while x < x1:
            if (x, z) not in skip:
                out.append((x, z))
            x += sx
        z += sz
    return out


# ----------------------------------------------------------------------------------------- drawing
K = 6.0
PAD = 18
INK = "#f1e8d6"
SOFT = "#c8bea8"
GOLD = "#ffcf7a"


def X(x):
    return PAD + (x + 64) * K


def Y(z):
    return PAD + (z + 64) * K


def f(v):
    return f"{v:.1f}".rstrip("0").rstrip(".")


def esc(s):
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def ch(i, j):
    return grid[j][i] if 0 <= i < N and 0 <= j < N else "#"


def edge_style(a, b):
    """How the boundary between two tile kinds is drawn (None: not drawn)."""
    pair = {a, b}
    if pair == {"G", "L"} or pair == {"G", ","}:
        return "railing"
    if pair == {"V", "S"}:
        return "barricade"
    if pair == {"G", "V"}:
        return "vaults"
    if pair == {"O", "S"}:
        return "hedge"
    if pair == {"O", "V"}:
        return "terrace"
    if "," in pair and pair & {"L", "V", "O"}:
        return "reeds"
    if pair & {"~", "="} and pair & set("SVGLO"):
        return "shore"
    if "#" in pair and pair & set("SVGLO"):
        return "trees"
    return None


def svg_open(w, h, extra=""):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {f(w)} {f(h)}" width="{f(w)}" height="{f(h)}" '
            f'font-family="Alegreya Sans, system-ui, sans-serif" {extra}>')


def defs():
    return """<defs>
<pattern id="trees" width="14" height="14" patternUnits="userSpaceOnUse"><rect width="14" height="14" fill="#101712"/>
<circle cx="4" cy="4" r="3.4" fill="#1b2a1e"/><circle cx="11" cy="10" r="3" fill="#18251a"/></pattern>
<pattern id="bog" width="16" height="12" patternUnits="userSpaceOnUse"><rect width="16" height="12" fill="#1f281f"/>
<path d="M3 9v-5M5 9v-6M7 9v-4M12 5v-3M14 5v-4" stroke="#43553a" stroke-width="1"/></pattern>
<pattern id="water" width="18" height="10" patternUnits="userSpaceOnUse"><rect width="18" height="10" fill="#0d2b31"/>
<path d="M2 6q3-2 6 0" stroke="#17464d" fill="none" stroke-width="1"/></pattern>
<radialGradient id="glow"><stop offset="0" stop-color="#8ff6ff" stop-opacity=".55"/><stop offset="1" stop-color="#8ff6ff" stop-opacity="0"/></radialGradient>
</defs>"""


def building_svg(b, ox, oy, k, labels, detail):
    """Floor plan of one building, its NW corner at (ox, oy) px, k px per metre."""
    out = []
    w, d = b["size"]
    P = lambda x, z: (ox + x * k, oy + z * k)
    out.append(f'<rect x="{f(ox)}" y="{f(oy)}" width="{f(w * k)}" height="{f(d * k)}" fill="#1e1b19"/>')
    for name, x0, z0, x1, z1 in b["rooms"]:
        a, c = P(x0, z0), P(x1, z1)
        out.append(f'<rect x="{f(a[0])}" y="{f(a[1])}" width="{f(c[0] - a[0])}" height="{f(c[1] - a[1])}" '
                   f'fill="{b["color"]}" fill-opacity=".26"/>')
    for x0, z0, x1, z1 in b.get("water", []):
        a, c = P(x0, z0), P(x1, z1)
        out.append(f'<rect x="{f(a[0])}" y="{f(a[1])}" width="{f(c[0] - a[0])}" height="{f(c[1] - a[1])}" fill="url(#water)"/>')
    for name, x0, z0, x1, z1 in b.get("bridges", []):
        a, c = P(x0, z0), P(x1, z1)
        out.append(f'<rect x="{f(a[0])}" y="{f(a[1])}" width="{f(c[0] - a[0])}" height="{f(c[1] - a[1])}" '
                   f'fill="#6b5536" stroke="#2a2018" stroke-width="1"/>')
        if detail:
            for t in range(1, int(z1 - z0)):
                yy = a[1] + t * k
                out.append(f'<line x1="{f(a[0])}" y1="{f(yy)}" x2="{f(c[0])}" y2="{f(yy)}" stroke="#4a3a24" stroke-width="1"/>')
    if "wheel" in b:
        wx, wz = b["wheel"]
        a = P(wx - 1.2, wz - 3.6)
        out.append(f'<rect x="{f(a[0])}" y="{f(a[1])}" width="{f(2.4 * k)}" height="{f(7.2 * k)}" rx="{f(k)}" '
                   f'fill="#3a2c1c" stroke="#a07a4a" stroke-width="{f(max(1, k / 6))}"/>')
    for name, x0, z0, x1, z1 in b.get("things", []):
        a, c = P(x0, z0), P(x1, z1)
        if name == "pews" and detail:
            z = z0
            while z < z1 - 0.2:
                p, q = P(x0, z), P(x1, z + 0.5)
                for xa, xb in ((x0, (x0 + x1) / 2 - 0.8), ((x0 + x1) / 2 + 0.8, x1)):
                    p, q = P(xa, z), P(xb, z + 0.5)
                    out.append(f'<rect x="{f(p[0])}" y="{f(p[1])}" width="{f(q[0] - p[0])}" height="{f(q[1] - p[1])}" fill="#6b5236"/>')
                z += 1.1
        else:
            out.append(f'<rect x="{f(a[0])}" y="{f(a[1])}" width="{f(c[0] - a[0])}" height="{f(c[1] - a[1])}" '
                       f'fill="#6b5236" fill-opacity=".85"/>')
    for x, z in b.get("millstones", []):
        c = P(x, z)
        out.append(f'<circle cx="{f(c[0])}" cy="{f(c[1])}" r="{f(1.1 * k)}" fill="#77736a" stroke="#2a2826"/>')
    for x, z in b.get("columns", []):
        c = P(x, z)
        out.append(f'<circle cx="{f(c[0])}" cy="{f(c[1])}" r="{f(max(2, 0.45 * k))}" fill="#e6dcc6"/>')
    for x0, z0, x1, z1, gaps, kind in b["walls"]:
        horiz = z0 == z1
        lo, hi = (x0, x1) if horiz else (z0, z1)
        cuts = [lo]
        for a, c in sorted(gaps):
            cuts += [a, c]
        cuts.append(hi)
        if kind == "arcade":
            continue
        width = {"outer": max(2.4, 0.5 * k), "wall": max(1.6, 0.3 * k), "screen": max(1.4, 0.25 * k),
                 "rail": max(1.2, 0.15 * k)}[kind]
        color = {"outer": "#efe4cc", "wall": "#d9ccb0", "screen": "#b9a8d6", "rail": "#9aa3ad"}[kind]
        dash = ' stroke-dasharray="3 3"' if kind == "rail" else ""
        for s in range(0, len(cuts), 2):
            a, c = cuts[s], cuts[s + 1]
            if c - a < 0.01:
                continue
            p = P(a, z0) if horiz else P(x0, a)
            q = P(c, z0) if horiz else P(x0, c)
            out.append(f'<line x1="{f(p[0])}" y1="{f(p[1])}" x2="{f(q[0])}" y2="{f(q[1])}" stroke="{color}" '
                       f'stroke-width="{f(width)}" stroke-linecap="square"{dash}/>')
    if labels:
        for name, x0, z0, x1, z1 in b["rooms"]:
            lx, lz = b.get("label_at", {}).get(name, ((x0 + x1) / 2, z0 + 1.4))
            c = P(lx, lz)
            out.append(f'<text x="{f(c[0])}" y="{f(c[1])}" text-anchor="middle" dominant-baseline="middle" '
                       f'font-size="14" fill="{INK}" paint-order="stroke" stroke="#1e1b19" stroke-width="4">{esc(name)}</text>')
        for name, x, z, kind in b.get("marks", []):
            c = P(x, z)
            glyph = {"up": "↑ ", "down": "↓ ", "altar": "", "dot": ""}[kind]
            if kind in ("altar", "dot"):
                out.append(f'<circle cx="{f(c[0])}" cy="{f(c[1] - 12)}" r="4" fill="{GOLD if kind == "altar" else SOFT}"/>')
            out.append(f'<text x="{f(c[0])}" y="{f(c[1] + 4)}" text-anchor="middle" font-size="13" fill="{SOFT}" '
                       f'paint-order="stroke" stroke="#1e1b19" stroke-width="4">{glyph}{esc(name)}</text>')
        for name, x0, z0, x1, z1 in b.get("bridges", []):
            c = P((x0 + x1) / 2, z1 + 0.9)
        if b.get("water"):
            c = P(16, 10)
            out.append(f'<text x="{f(c[0])}" y="{f(c[1])}" text-anchor="middle" dominant-baseline="middle" font-size="13" '
                       f'fill="#9fd6dc" paint-order="stroke" stroke="#0d2b31" stroke-width="4">the race (water)</text>')
    return "".join(out)


def gate_badge(n, x, y, r=11, cost=None, below=True):
    s = (f'<circle cx="{f(x)}" cy="{f(y)}" r="{r}" fill="{GOLD}" stroke="#2a2016" stroke-width="2"/>'
         f'<text x="{f(x)}" y="{f(y + 0.5)}" text-anchor="middle" dominant-baseline="middle" font-size="13" '
         f'font-weight="700" fill="#2a2016">{n}</text>')
    return s


def map_svg():
    W = H = PAD * 2 + 128 * K
    o = [svg_open(W, H, 'role="img" aria-label="Hallowmere main loop map"'), defs()]
    o.append(f'<rect width="{f(W)}" height="{f(H)}" fill="#141914"/>')
    for j in range(N):
        for i in range(N):
            c = grid[j][i]
            x, y = X(-64 + i * CELL), Y(-64 + j * CELL)
            s = CELL * K + 0.6
            if c == "#":
                fillc = "url(#trees)"
            elif c in "~=":
                fillc = "url(#water)"
            elif c == ",":
                fillc = "url(#bog)"
            elif c in AREAS and AREAS[c]["out"]:
                fillc = AREAS[c]["color"]
            else:
                continue
            op = ' fill-opacity=".30"' if c in AREAS else ""
            if c in AREAS:
                o.append(f'<rect x="{f(x)}" y="{f(y)}" width="{f(s)}" height="{f(s)}" fill="#171c17"/>')
            o.append(f'<rect x="{f(x)}" y="{f(y)}" width="{f(s)}" height="{f(s)}" fill="{fillc}"{op}/>')
    # the star in the lake
    sx, sz = 6, -57
    o.append(f'<circle cx="{f(X(sx))}" cy="{f(Y(sz))}" r="{f(16 * K)}" fill="url(#glow)"/>')
    o.append(f'<circle cx="{f(X(sx))}" cy="{f(Y(sz))}" r="{f(7 * K)}" fill="none" stroke="#8ff6ff" stroke-opacity=".7" stroke-width="2" stroke-dasharray="3 6"/>')
    o.append(f'<text x="{f(X(sx))}" y="{f(Y(sz) + 3)}" text-anchor="middle" font-size="13" fill="#bff8ff">the thing in the lake</text>')
    # boundaries along tile edges
    segs = {}
    for j in range(N):
        for i in range(N):
            a = ch(i, j)
            for di, dj in ((1, 0), (0, 1)):
                b = ch(i + di, j + dj)
                if a == b:
                    continue
                st = edge_style(a, b)
                if not st:
                    continue
                if di:
                    x0 = x1 = -64 + (i + 1) * CELL
                    z0, z1 = -64 + j * CELL, -64 + (j + 1) * CELL
                else:
                    z0 = z1 = -64 + (j + 1) * CELL
                    x0, x1 = -64 + i * CELL, -64 + (i + 1) * CELL
                segs.setdefault(st, []).append((x0, z0, x1, z1))
    style = {
        "trees": 'stroke="#2c4430" stroke-width="3"',
        "shore": 'stroke="#2f7f86" stroke-width="2"',
        "reeds": 'stroke="#6f8a4a" stroke-width="3" stroke-dasharray="2 4"',
        "hedge": 'stroke="#5d7f3e" stroke-width="6" stroke-dasharray="7 3"',
        "barricade": 'stroke="#b07a3e" stroke-width="7" stroke-dasharray="9 4"',
        "railing": 'stroke="#d6dbe2" stroke-width="2.5"',
        "vaults": 'stroke="#9d98ae" stroke-width="9" stroke-dasharray="14 4"',
        "terrace": 'stroke="#8e8b84" stroke-width="3"',
    }
    for st, lst in segs.items():
        for x0, z0, x1, z1 in lst:
            o.append(f'<line x1="{f(X(x0))}" y1="{f(Y(z0))}" x2="{f(X(x1))}" y2="{f(Y(z1))}" {style[st]}/>')
            if st == "railing":  # posts and finials
                n = int(max(abs(x1 - x0), abs(z1 - z0)) / 1.33)
                for t in range(n + 1):
                    px = X(x0 + (x1 - x0) * t / n)
                    py = Y(z0 + (z1 - z0) * t / n)
                    o.append(f'<circle cx="{f(px)}" cy="{f(py)}" r="2" fill="#d6dbe2"/>')
    # crown wall along the camp's south edge, broken where the poacher came through
    cw = DATA["crown_wall"]
    for a, b in cw["spans"]:
        o.append(f'<line x1="{f(X(a))}" y1="{f(Y(cw["z"]))}" x2="{f(X(b))}" y2="{f(Y(cw["z"]))}" stroke="#8e8b84" stroke-width="6" stroke-dasharray="10 3"/>')
    o.append(f'<text x="{f(X(0))}" y="{f(Y(63))}" text-anchor="middle" font-size="13" fill="{SOFT}">the crown\'s wall, broken</text>')
    # outdoor dressing (sketch level)
    def dot(x, z, r, c, op=1):
        o.append(f'<circle cx="{f(X(x))}" cy="{f(Y(z))}" r="{f(r)}" fill="{c}" fill-opacity="{op}"/>')

    def box(x0, z0, x1, z1, c, op=1, stroke=None):
        st = f' stroke="{stroke}" stroke-width="1.5"' if stroke else ""
        o.append(f'<rect x="{f(X(x0))}" y="{f(Y(z0))}" width="{f((x1 - x0) * K)}" height="{f((z1 - z0) * K)}" fill="{c}" fill-opacity="{op}"{st}/>')

    for d in DATA["dressing"]:
        k = d["kind"]
        if k == "campfire":
            dot(*d["at"], 6, "#ff8a3a")
            dot(*d["at"], 14, "#ff8a3a", .18)
        elif k in ("leanto", "jetty", "boat"):
            box(*d["rect"][:2], *d["rect"][2:], {"leanto": "#5a4a32", "jetty": "#6b5536", "boat": "#5a4630"}[k])
        elif k == "ruin":
            box(*d["rect"][:2], *d["rect"][2:], "none", 1, "#8e8b84" if d.get("name") == "watch post" else SOFT)
        elif k == "cottage":
            box(*d["rect"][:2], *d["rect"][2:], "#8a7458", .9, "#efe4cc")
        elif k == "gibbet":
            dot(*d["at"], 4, "#d9ccb0")
        elif k == "well":
            dot(*d["at"], 5, "#77736a")
        elif k == "shed":
            box(*d["rect"][:2], *d["rect"][2:], "#5e5a52" if d["area"] == "V" else "#7a5a3a", .9, "#efe4cc")
        elif k == "smithy":
            box(*d["rect"][:2], *d["rect"][2:], "#6e665c", .9, "#efe4cc")
        elif k == "cart":
            dot(*d["at"], 5, "#8a6a3a")
        elif k == "stall":
            box(*d["rect"][:2], *d["rect"][2:], "#7a5a3a", .8)
        elif k == "graves":
            for gx, gz in grid_cells(d):
                box(gx, gz, gx + d["size"][0], gz + d["size"][1], "#bdb6cc", .55)
        elif k == "yew":
            dot(*d["at"], 9, "#22331f")
        elif k == "charnel":
            box(*d["rect"][:2], *d["rect"][2:], "#6c677c", .9, "#efe4cc")
        elif k == "netrack":
            x = (d["rect"][0] + d["rect"][2]) / 2
            o.append(f'<line x1="{f(X(x))}" y1="{f(Y(d["rect"][1]))}" x2="{f(X(x))}" y2="{f(Y(d["rect"][3]))}" stroke="#a7b7bd" stroke-width="2" stroke-dasharray="2 2"/>')
        elif k == "orchard":
            for ox, oz in grid_cells(d):
                dot(ox, oz, 6, "#3f6a3a")
        elif k == "hive":
            dot(*d["at"], 2.6, "#d8b04a")
        elif k == "deadtree":
            dot(*d["at"], 3, "#3a3326")
        elif k == "shrine":
            x, z = d["at"]
            box(x - 1.25, z - 1.6, x + 0.95, z + 1.6, "#8a857a", .95, "#6ae8ff")
        elif k == "keeper_shed":
            box(*d["rect"][:2], *d["rect"][2:], "#6a5842", .9, "#4a7a30")
        elif k == "bell":
            dot(*d["at"], 5, "#c8a24a")
        elif k == "desk":
            box(*d["rect"][:2], *d["rect"][2:], "#5a4030", .9)
        elif k == "drowned_roof":
            pts = " L".join(f"{f(X(x))} {f(Y(z))}" for x, z in d["poly"])
            o.append(f'<path d="M{pts} Z" fill="#4a3e2c" stroke="#6b5a40"/>')
    # buildings
    for key, b in BUILDINGS.items():
        ax, az = b["at"]
        o.append(building_svg(b, X(ax), Y(az), K, False, False))
    # the loop
    pts = " ".join(f"{f(X(x))},{f(Y(z))}" for x, z in ROUTE)
    o.append(f'<polyline points="{pts}" fill="none" stroke="#fff4dc" stroke-opacity=".55" stroke-width="2.5" stroke-dasharray="1 7" stroke-linecap="round" stroke-linejoin="round"/>')
    # future: boardwalk shortcut over the bog, up/down hooks, dead ends
    o.append(f'<path d="M{f(X(0))} {f(Y(8))} C{f(X(-6))} {f(Y(-4))} {f(X(6))} {f(Y(-12))} {f(X(1))} {f(Y(-24))}" fill="none" stroke="#9fe3ff" stroke-width="2.5" stroke-dasharray="8 6"/>')
    o.append(f'<text x="{f(X(-17))}" y="{f(Y(3))}" font-size="13" fill="#9fe3ff" paint-order="stroke" stroke="#141914" stroke-width="4">boardwalk (later)</text>')
    for glyph, label, x, z in FUTURE:
        g = "↑" if glyph == "up" else "↓"
        o.append(f'<circle cx="{f(X(x))}" cy="{f(Y(z))}" r="9" fill="#141914" stroke="#9fe3ff" stroke-width="1.5" stroke-dasharray="3 2"/>'
                 f'<text x="{f(X(x))}" y="{f(Y(z) + 1)}" text-anchor="middle" dominant-baseline="middle" font-size="13" font-weight="700" fill="#9fe3ff">{g}</text>')
    for label, x, z in DEAD_ENDS:
        o.append(f'<text x="{f(X(x))}" y="{f(Y(z))}" text-anchor="middle" font-size="13" fill="{SOFT}" paint-order="stroke" stroke="#141914" stroke-width="4">{esc(label)}</text>')
    # gates
    for n, between, name, st, cost, x, z, axis in GATES:
        o.append(gate_badge(n, X(x), Y(z)))
    # area labels
    for key, a in AREAS.items():
        lx, lz = a["label"]
        o.append(f'<text x="{f(X(lx))}" y="{f(Y(lz))}" text-anchor="middle" font-family="IM Fell English SC, Georgia, serif" '
                 f'font-size="19" fill="{INK}" paint-order="stroke" stroke="#141914" stroke-width="5">{esc(a["name"])}</text>')
    o.append(f'<text x="{f(X(-4))}" y="{f(Y(-6))}" text-anchor="middle" font-family="IM Fell English SC, Georgia, serif" '
             f'font-size="19" fill="#b9c79a" paint-order="stroke" stroke="#141914" stroke-width="5">The Drowned Bog</text>')
    o.append(f'<text x="{f(X(-40))}" y="{f(Y(-60))}" text-anchor="middle" font-family="IM Fell English SC, Georgia, serif" '
             f'font-size="19" fill="#9fd6dc" paint-order="stroke" stroke="#0d2b31" stroke-width="5">Hallowmere</text>')
    o.append(f'<text x="{f(X(-62))}" y="{f(Y(20))}" font-size="13" fill="#9fd6dc" transform="rotate(-90 {f(X(-62))} {f(Y(20))})" text-anchor="middle">the river</text>')
    # scale bar and camera
    sx0, sy = X(22), Y(62.4)
    o.append(f'<line x1="{f(sx0)}" y1="{f(sy)}" x2="{f(sx0 + 20 * K)}" y2="{f(sy)}" stroke="{INK}" stroke-width="2"/>'
             f'<text x="{f(sx0 + 10 * K)}" y="{f(sy - 6)}" text-anchor="middle" font-size="13" fill="{INK}">20 m</text>')
    cx, cy = X(62), Y(61)
    o.append(f'<path d="M{f(cx)} {f(cy)} l-16 -16" stroke="{INK}" stroke-width="2" marker-end="none"/>'
             f'<path d="M{f(cx - 16)} {f(cy - 16)} l9 1 l-8 8 z" fill="{INK}"/>'
             f'<text x="{f(cx - 22)}" y="{f(cy - 18)}" text-anchor="end" font-size="13" fill="{INK}">camera looks this way</text>')
    o.append("</svg>")
    return "".join(o)


def plan_svg(key):
    b = BUILDINGS[key]
    k = 15.0
    w, d = b["size"]
    m = 40
    ml = 150 if any(x == 0 for x, z in b["doors"].values()) else 64
    mr = 150 if any(x == w for x, z in b["doors"].values()) else m
    W, H = w * k + ml + mr, d * k + m * 2
    o = [svg_open(W, H, f'role="img" aria-label="{esc(b["name"])} floor plan"'), defs()]
    o.append(f'<rect width="{f(W)}" height="{f(H)}" fill="#141914"/>')
    o.append(building_svg(b, ml, m, k, True, True))
    for n, (x, z) in b["doors"].items():
        g = next(gt for gt in GATES if gt[0] == n)
        px, py = ml + x * k, m + z * k
        o.append(gate_badge(n, px, py))
        # where the door leads
        side = g[1].split("-")
        other = [s for s in side if s != key][0]
        tx, ty, anchor = px, py, "middle"
        if z == 0:
            ty -= 17
        elif z == d:
            ty += 27
        elif x == 0:
            tx -= 16
            ty += 4
            anchor = "end"
        elif x == w:
            tx += 16
            ty += 4
            anchor = "start"
        o.append(f'<text x="{f(tx)}" y="{f(ty)}" text-anchor="{anchor}" font-size="13" fill="{GOLD}">'
                 f'{esc(g[2])} → {esc(AREAS[other]["short"])}</text>')
    o.append("</svg>")
    return "".join(o)


def layout_text():
    rows = ["".join(r) for r in grid]
    return "\n".join(f"{j:2d} {r}" for j, r in enumerate(rows))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "map.svg"), "w", encoding="utf-8") as fh:
        fh.write(map_svg())
    for key, name in (("C", "chapel"), ("I", "inn"), ("M", "mill")):
        with open(os.path.join(OUT, f"{name}.svg"), "w", encoding="utf-8") as fh:
            fh.write(plan_svg(key))
    with open(os.path.join(OUT, "layout.txt"), "w", encoding="utf-8") as fh:
        fh.write(layout_text() + "\n")
    open(os.path.join(OUT, ".gdignore"), "w").close()
    print(layout_text())
