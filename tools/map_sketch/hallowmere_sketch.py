"""Hallowmere main-loop sketch: the layout grid, the map and the three building plans as SVG.

The design data for docs/superpowers/specs/2026-12-01-hallowmere-map-design.md. Edit the data here
and rerun (python tools/map_sketch/hallowmere_sketch.py) to redraw. World metres: x east, z south,
the map box -64..64 on both; 4 m tiles, row 0 = north (the lake).
"""
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "docs", "superpowers", "specs", "hallowmere-map")

# ----------------------------------------------------------------------------------------- layout
N = 32
CELL = 4
grid = [["#"] * N for _ in range(N)]


def fill(c, i0, j0, i1, j1):
    for j in range(j0, j1 + 1):
        for i in range(i0, i1 + 1):
            grid[j][i] = c


fill("~", 0, 0, 31, 2)    # the lake
fill("~", 0, 3, 18, 3)
fill("~", 27, 3, 31, 3)
fill("=", 0, 3, 1, 31)    # the river, down the west edge into the lake
fill("L", 2, 4, 18, 9)    # lake shore
fill("L", 2, 10, 2, 11)
fill("L", 9, 10, 10, 11)
fill("O", 2, 13, 10, 26)  # orchard
fill("=", 2, 12, 10, 12)  # the mill race, river -> bog
fill("M", 3, 10, 8, 14)   # THE MILL (straddles the race)
fill(",", 11, 10, 18, 17) # the drowned bog (centre)
fill("C", 19, 3, 26, 8)   # THE CHAPEL
fill("G", 19, 9, 28, 17)  # graveyard
fill("V", 11, 18, 23, 24) # village square
fill("I", 24, 18, 29, 21) # THE INN
fill("S", 11, 25, 20, 30) # poacher's camp (start)

AREAS = {
    "S": dict(name="Poacher's Camp", short="Camp", color="#c9a46c", out=True, label=(0, 54)),
    "V": dict(name="Village Square", short="Village", color="#c9a77a", out=True, label=(4, 30)),
    "I": dict(name="The Drowned Lantern", short="Inn", color="#d59a6a", out=False, label=(44, 27)),
    "G": dict(name="Graveyard", short="Graveyard", color="#a7a1bd", out=True, label=(36, -16)),
    "C": dict(name="The Chapel", short="Chapel", color="#b9a8d6", out=False, label=(28, -55)),
    "L": dict(name="Lake Shore", short="Shore", color="#86b3c2", out=True, label=(-26, -42)),
    "M": dict(name="Weir Mill", short="Mill", color="#c79a62", out=False, label=(-40, -27)),
    "O": dict(name="The Orchard", short="Orchard", color="#7fae8a", out=True, label=(-36, 22)),
}

# gates: id, between, name, style, cost, world x, z, axis of the barrier ('x': runs east-west)
GATES = [
    (1, "S-V", "The Barricade", "carts and hay", 750, 2, 36, "x"),
    (2, "S-O", "Bramble Gap", "bramble", 750, -20, 42, "z"),
    (3, "V-I", "Inn Doors", "door", 1000, 32, 13, "z"),
    (4, "O-M", "Mill Door", "door", 1000, -39.75, -4, "x"),
    (5, "I-G", "Wake Door", "door", 1250, 49, 8, "x"),
    (6, "M-L", "Loading Doors", "door", 1250, -37.5, -24, "x"),
    (7, "G-C", "South Porch", "door", 1500, 28.5, -28, "x"),
    (8, "L-C", "West Doors", "door", 1500, 12, -39.5, "z"),
]

# buildings: origin = NW corner (world), size, rooms (x0, z0, x1, z1 local), walls with openings
BUILDINGS = {
    "C": dict(
        name="The Chapel", at=(12, -52), size=(32, 24), color="#b9a8d6",
        rooms=[("Tower", 0, 0, 8, 8), ("Narthex", 0, 8, 8, 24), ("North aisle", 8, 0, 26, 6),
               ("Nave", 8, 6, 26, 18), ("South aisle", 8, 18, 26, 24), ("Lady chapel", 26, 0, 32, 6),
               ("Chancel", 26, 6, 32, 18), ("Vestry", 26, 18, 32, 24)],
        # (x0, z0, x1, z1, [(from, to) openings along the wall], kind)
        walls=[(0, 0, 32, 0, [], "outer"), (32, 0, 32, 24, [], "outer"), (0, 24, 32, 24, [(15, 18)], "outer"),
               (0, 0, 0, 24, [(11, 14)], "outer"),
               (0, 8, 8, 8, [(5, 6.5)], "wall"), (8, 0, 8, 24, [(9, 15), (19, 22)], "wall"),
               (8, 6, 26, 6, [], "arcade"), (8, 18, 26, 18, [], "arcade"),
               (26, 6, 26, 18, [(10.5, 13.5)], "screen"), (26, 0, 26, 6, [(2, 3.5)], "wall"),
               (26, 18, 26, 24, [(20, 21.5)], "wall"), (26, 6, 32, 6, [(28, 29.5)], "wall"),
               (26, 18, 32, 18, [(28, 29.5)], "wall")],
        columns=[(x, z) for z in (6, 18) for x in (11, 15.5, 20, 24.5)],
        things=[("pews", 10, 7.5, 24, 10.5), ("pews", 10, 13.5, 24, 16.5)],
        marks=[("Reliquary", 29, 12.6, "altar"), ("font", 4, 16, "dot"), ("bell rope", 4, 5.2, "up"),
               ("crypt stair", 29, 4.4, "down")],
        label_at={"Nave": (17, 12.1)},
        doors={7: (16.5, 24), 8: (0, 12.5)},
    ),
    "I": dict(
        name="The Drowned Lantern", at=(32, 8), size=(24, 16), color="#d59a6a",
        rooms=[("Taproom", 0, 0, 12, 10), ("Snug", 0, 10, 12, 16), ("Wake room", 12, 0, 24, 6),
               ("Kitchen", 12, 6, 20, 16), ("Stair hall", 20, 6, 24, 16)],
        walls=[(0, 0, 24, 0, [(16, 18)], "outer"), (24, 0, 24, 16, [], "outer"), (0, 16, 24, 16, [], "outer"),
               (0, 0, 0, 16, [(3.5, 6.5)], "outer"),
               (0, 10, 12, 10, [(4, 8)], "wall"), (12, 0, 12, 6, [(2, 3.5)], "wall"), (12, 6, 12, 10, [], "wall"),
               (12, 10, 12, 16, [(12, 13.5)], "wall"), (12, 6, 20, 6, [], "wall"),
               (20, 6, 24, 6, [(21, 22.5)], "wall"), (20, 6, 20, 16, [(10, 11.5)], "wall")],
        columns=[],
        things=[("bar", 9.6, 2.4, 10.6, 8.6), ("biers", 14, 2.6, 22.5, 5.2)],
        marks=[("hearth", 2, 14.6, "dot"), ("stair up", 22, 9, "up"), ("cellar", 22, 14, "down")],
        doors={3: (0, 5), 5: (17, 0)},
    ),
    "M": dict(
        name="Weir Mill", at=(-52, -24), size=(24, 20), color="#c79a62",
        rooms=[("Wheel room", 0, 0, 8, 20), ("Grinding floor", 8, 0, 24, 8), ("Sack store", 8, 12, 18, 20),
               ("Office", 18, 12, 24, 20)],
        walls=[(0, 0, 24, 0, [(13, 16)], "outer"), (24, 0, 24, 20, [(8, 12)], "outer"), (0, 20, 24, 20, [(11, 13.5)], "outer"),
               (0, 0, 0, 20, [(8, 12)], "outer"),
               (8, 0, 8, 8, [(3, 5)], "wall"), (8, 12, 8, 20, [(15, 17)], "wall"), (18, 12, 18, 20, [(15, 16.5)], "wall"),
               (8, 8, 24, 8, [(20, 22)], "rail"), (8, 12, 24, 12, [(20, 22)], "rail")],
        columns=[],
        water=[(-2.4, 8, 26.4, 12)],
        bridges=[("gantry", 2.5, 8, 5, 12), ("sluice walk", 20, 8, 22, 12)],
        things=[("sacks", 9.5, 15.5, 13, 18.8)],
        millstones=[(13, 4), (19, 4)],
        marks=[("loft ladder", 21, 17.5, "up")],
        wheel=(-1.6, 10),
        doors={6: (14.5, 0), 4: (12.25, 20)},
    ),
}

FUTURE = [  # (glyph, label, world x, z)
    ("up", "Bell tower", 16, -48), ("down", "Crypt (story end)", 41, -49), ("up", "Inn upstairs", 54, 17),
    ("down", "Inn cellar", 54, 22), ("up", "Mill loft", -31, -6.5),
]
DEAD_ENDS = [("Jetty", -6, -58), ("Charnel house", 48, -12), ("Smithy", 22, 30), ("Hostel ruin", -49, -43)]

ROUTE = [(2, 48), (2, 36), (2, 22), (20, 13), (32, 13), (38, 13), (44, 10.75), (48, 11), (49, 8), (42, -6),
         (30, -20), (28.5, -28), (28.5, -32), (22, -40), (14, -40), (12, -39.5), (0, -38), (-20, -34),
         (-37.5, -28), (-37.5, -24), (-37.5, -20), (-44, -20), (-48.25, -20), (-48.25, -8), (-44, -8),
         (-39.75, -8), (-39.75, -4), (-32, 8), (-28, 34), (-20, 42), (-8, 46), (2, 48)]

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
        out.append(f'<circle cx="{f(c[0])}" cy="{f(c[1])}" r="{f(1.4 * k)}" fill="#77736a" stroke="#2a2826"/>')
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
    for a, b in ((-20, -6), (6, 20)):
        o.append(f'<line x1="{f(X(a))}" y1="{f(Y(60.5))}" x2="{f(X(b))}" y2="{f(Y(60.5))}" stroke="#8e8b84" stroke-width="6" stroke-dasharray="10 3"/>')
    o.append(f'<text x="{f(X(0))}" y="{f(Y(63))}" text-anchor="middle" font-size="13" fill="{SOFT}">the crown\'s wall, broken</text>')
    # outdoor dressing (sketch level)
    def dot(x, z, r, c, op=1):
        o.append(f'<circle cx="{f(X(x))}" cy="{f(Y(z))}" r="{f(r)}" fill="{c}" fill-opacity="{op}"/>')

    def box(x0, z0, x1, z1, c, op=1, stroke=None):
        st = f' stroke="{stroke}" stroke-width="1.5"' if stroke else ""
        o.append(f'<rect x="{f(X(x0))}" y="{f(Y(z0))}" width="{f((x1 - x0) * K)}" height="{f((z1 - z0) * K)}" fill="{c}" fill-opacity="{op}"{st}/>')

    # camp
    dot(2, 48, 6, "#ff8a3a")
    dot(2, 48, 14, "#ff8a3a", .18)
    box(8, 44, 13, 47, "#5a4a32")
    box(-13, 45, -7, 51, "none", 1, "#8e8b84")
    # village: cottage terrace on the west edge, gibbet, well, smithy, stalls, flood bank
    for z0 in (9, 16.5, 24, 31.5):
        box(-19.6, z0, -13.6, z0 + 5.5, "#8a7458", .9, "#efe4cc")
    dot(6, 16, 4, "#d9ccb0")
    dot(-4, 22, 5, "#77736a")
    box(18, 26, 26, 34, "#5e5a52", .9, "#efe4cc")
    for x in (-6, 0, 6):
        box(x, 28, x + 3.5, 30, "#7a5a3a", .8)
    # graveyard: rows of graves, mausoleums, yews, charnel house
    for gz in range(-24, 4, 4):
        for gx in range(16, 42, 3):
            if (gx, gz) in ((28, -24), (28, -20), (31, -24), (31, -20), (25, -24)):
                continue
            box(gx, gz, gx + 1.2, gz + 2, "#bdb6cc", .55)
    for x, z in ((18, -18), (40, -2), (22, 2)):
        dot(x, z, 9, "#22331f")
    box(44, -16, 52, -8, "#6c677c", .9, "#efe4cc")
    # shore: jetty, boats, net racks, hostel ruin
    box(-7.2, -62, -4.8, -48, "#6b5536")
    for x, z in ((-20, -44), (-14, -46)):
        box(x, z, x + 4.5, z + 1.8, "#5a4630")
    for x in (-34, -30, -26):
        o.append(f'<line x1="{f(X(x))}" y1="{f(Y(-36))}" x2="{f(X(x))}" y2="{f(Y(-30))}" stroke="#a7b7bd" stroke-width="2" stroke-dasharray="2 2"/>')
    box(-54, -46, -44, -40, "none", 1, "#c8bea8")
    # orchard: tree rows, cider press, hives
    for oz in range(-1, 44, 6):
        for ox in range(-52, -22, 6):
            dot(ox, oz, 6, "#3f6a3a")
    box(-50, 37, -44, 43, "#7a5a3a", .9, "#efe4cc")
    for x in (-30, -28, -26):
        dot(x, 40, 2.6, "#d8b04a")
    # bog: dead trees, a drowned roof
    for x, z in ((-12, -16), (4, -2), (-2, -20), (8, 4)):
        dot(x, z, 3, "#3a3326")
    o.append(f'<path d="M{f(X(-10))} {f(Y(-4))} L{f(X(-4))} {f(Y(-8))} L{f(X(2))} {f(Y(-4))} Z" fill="#4a3e2c" stroke="#6b5a40"/>')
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
    W, H = w * k + ml + m, d * k + m * 2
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
