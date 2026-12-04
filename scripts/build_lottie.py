"""Generates the Tide Lottie set for One Word at a Time. Run: python3 build_lottie.py <outdir>"""
import json, sys, os, math

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)

def rgb(h):
    h = h.lstrip('#')
    return [round(int(h[i:i + 2], 16) / 255, 4) for i in (0, 2, 4)] + [1]

AQUA, LAGOON, SHALLOWS, FOAM, ABYSS, KOI, WHITE = map(rgb, ['#85CED1', '#6DC0C4', '#BFE6E8', '#F3FBFB', '#082830', '#FF7A5C', '#FFFFFF'])

EASE = ([0.2, 1], [0.4, 0])       # (in x,y) (out x,y)  — soft water ease-out
LIN = ([0.5, 0.5], [0.5, 0.5])
IN = ([0.9, 0.7], [0.6, 0])       # gravity
INOUT = ([0.4, 1], [0.6, 0])

def st(v):
    return {"a": 0, "k": v}

def an(keys):
    """keys: [(t, value, ease)] ; value scalar or list"""
    out = []
    for n, (t, v, e) in enumerate(keys):
        s = v if isinstance(v, list) else [v]
        k = {"t": t, "s": s}
        if n < len(keys) - 1:
            (ix, iy), (ox, oy) = e or EASE
            k["i"] = {"x": [ix], "y": [iy]}
            k["o"] = {"x": [ox], "y": [oy]}
        out.append(k)
    return {"a": 1, "k": out}

def tr(p=None, s=None, r=None, o=None, a=None):
    return {"ty": "tr", "p": p or st([0, 0]), "a": a or st([0, 0]), "s": s or st([100, 100]),
            "r": r or st(0), "o": o or st(100), "sk": st(0), "sa": st(0)}

def gr(name, items, **t):
    return {"ty": "gr", "nm": name, "it": items + [tr(**t)]}

def fill(c, o=100):
    return {"ty": "fl", "nm": "Fill", "c": st(c), "o": o if isinstance(o, dict) else st(o), "r": 1}

def stroke(c, w, o=100):
    return {"ty": "st", "nm": "Stroke", "c": st(c), "o": o if isinstance(o, dict) else st(o),
            "w": w if isinstance(w, dict) else st(w), "lc": 2, "lj": 2}

def el(w, h=None, p=(0, 0)):
    return {"ty": "el", "nm": "Ellipse", "p": st(list(p)), "s": st([w, h or w]), "d": 1}

def rc(w, h, r=0, p=(0, 0)):
    return {"ty": "rc", "nm": "Rect", "p": st(list(p)), "s": st([w, h]), "r": st(r), "d": 1}

def bez(v, i=None, o=None, c=True):
    z = [[0, 0]] * len(v)
    return {"i": [list(x) for x in (i or z)], "o": [list(x) for x in (o or z)], "v": [list(x) for x in v], "c": c}

def sh(b):
    return {"ty": "sh", "nm": "Path", "ks": b if "a" in b else st(b)}

def trim(e, s=None):
    return {"ty": "tm", "nm": "Trim", "s": s or st(0), "e": e, "o": st(0), "m": 1}

def layer(name, shapes, op, p=None, s=None, r=None, o=None, a=None, ip=0):
    return {"ddd": 0, "ty": 4, "nm": name, "sr": 1, "ao": 0, "bm": 0, "ip": ip, "op": op, "st": 0,
            "ks": {"o": o or st(100), "r": r or st(0), "p": p or st([0, 0, 0]), "a": a or st([0, 0, 0]), "s": s or st([100, 100, 100])},
            "shapes": shapes}

def comp(name, w, h, op, layers, markers=None):
    for n, l in enumerate(layers):
        l["ind"] = n + 1
    d = {"v": "5.9.0", "fr": 60, "ip": 0, "op": op, "w": w, "h": h, "nm": name, "ddd": 0, "assets": [], "layers": layers,
         "markers": [{"tm": t, "cm": c, "dr": dr} for (t, c, dr) in (markers or [])]}
    with open(os.path.join(OUT, name + ".json"), "w") as f:
        json.dump(d, f, separators=(",", ":"))
    return d

def wave(period, n, amp, base, depth, phase=0.0):
    """Closed wave strip, n periods wide, bezier-approximated sine."""
    q = period / 4
    pts, ins, outs = [], [], []
    k = q * 0.3642 * 2  # handle length for sine approximation
    steps = n * 4
    for j in range(steps + 1):
        x = j * q
        ang = (j / 4 + phase) * 2 * math.pi
        y = base - amp * math.sin(ang)
        slope = -amp * math.cos(ang) * (2 * math.pi / period)
        pts.append([round(x, 2), round(y, 2)])
        ins.append([round(-k / 2, 2), round(-slope * k / 2, 2)])
        outs.append([round(k / 2, 2), round(slope * k / 2, 2)])
    ins[0] = [0, 0]; outs[-1] = [0, 0]
    pts += [[n * period, depth], [0, depth]]
    ins += [[0, 0], [0, 0]]; outs += [[0, 0], [0, 0]]
    return bez(pts, ins, outs)

# 1 ── splash_drop ────────────────────────────────────────────────────────────
N = 96
drop = bez([(0, -28), (16, 8), (0, 24), (-16, 8)], [(0, 0), (0, -14), (9, 0), (0, 9)], [(0, 0), (0, 9), (-9, 0), (0, -14)])
def ring(t0, wmax, sw):
    return layer("ring", [gr("ring", [el(100, 30), stroke(FOAM, sw)])], N,
                 p=st([200, 262, 0]),
                 s=an([(t0, [10, 10, 100], EASE), (t0 + 46, [wmax, wmax, 100], None)]),
                 o=an([(t0 - 1, 0, LIN), (t0, 100, EASE), (t0 + 46, 0, None)]))
comp("splash_drop", 400, 400, N, [
    layer("pivot dot", [gr("dot", [el(26), fill(KOI)])], N, p=st([158, 190, 0]),
          s=an([(40, [0, 0, 100], EASE), (58, [100, 100, 100], None)])),
    layer("pebble", [gr("pill", [rc(200, 66, 33), fill(ABYSS)])], N, p=st([200, 190, 0]),
          s=an([(30, [0, 0, 100], ([0.3, 1.5], [0.4, 0])), (52, [100, 100, 100], None)]),
          o=an([(29, 0, LIN), (30, 100, None)])),
    layer("drop", [gr("drop", [sh(drop), fill(ABYSS)])], N,
          p=an([(0, [200, -40, 0], IN), (24, [200, 236, 0], None)]),
          s=an([(20, [150, 150, 100], LIN), (24, [120, 185, 100], LIN), (30, [220, 40, 100], None)]),
          o=an([(24, 100, LIN), (31, 0, None)])),
    ring(26, 300, 5), ring(36, 220, 4),
    layer("settled ripple", [gr("ripple", [el(190, 30), stroke(ABYSS, 4)])], N, p=st([200, 268, 0]),
          o=an([(54, 0, EASE), (76, 100, None)]),
          s=an([(54, [60, 60, 100], EASE), (76, [100, 100, 100], None)])),
], markers=[(24, "impact", 0), (58, "mark_settled", 0)])

# 2 ── wave_loop ──────────────────────────────────────────────────────────────
N = 240
comp("wave_loop", 400, 120, N, [
    layer("water", [gr("w", [sh(wave(400, 3, 12, 30, 120)), fill(AQUA)])], N,
          p=an([(0, [0, 0, 0], LIN), (N, [-400, 0, 0], None)])),
    layer("foam crest", [gr("w", [sh(wave(400, 3, 9, 24, 120, 0.5)), fill(SHALLOWS)])], N,
          p=an([(0, [-400, 0, 0], LIN), (N, [0, 0, 0], None)])),
])

# 3 ── play_pause ─────────────────────────────────────────────────────────────
N = 19
def morph(a, b):
    return {"a": 1, "k": [{"t": 0, "s": [bez(a)], "i": {"x": 0.2, "y": 1}, "o": {"x": 0.4, "y": 0}}, {"t": 18, "s": [bez(b)]}]}
comp("play_pause", 120, 120, N, [
    layer("glyph", [
        gr("left", [sh(morph([(46, 34), (67, 47), (67, 73), (46, 86)], [(41, 36), (53, 36), (53, 84), (41, 84)])), fill(FOAM), stroke(FOAM, 4)]),
        gr("right", [sh(morph([(67, 47), (88, 60), (88, 60), (67, 73)], [(67, 36), (79, 36), (79, 84), (67, 84)])), fill(FOAM), stroke(FOAM, 4)]),
    ], N),
    layer("disc", [gr("disc", [el(120), fill(ABYSS)])], N, p=st([60, 60, 0]),
          s=an([(0, [100, 100, 100], EASE), (6, [92, 92, 100], EASE), (18, [100, 100, 100], None)])),
], markers=[(0, "play", 0), (18, "pause", 0)])

# 4 ── ripple_tap ─────────────────────────────────────────────────────────────
N = 30
def tap(t0, sw):
    return layer("ripple", [gr("r", [el(180), stroke(ABYSS, sw)])], N, p=st([100, 100, 0]),
                 s=an([(t0, [15, 15, 100], EASE), (t0 + 24, [100, 100, 100], None)]),
                 o=an([(t0, 60, EASE), (t0 + 24, 0, None)]), ip=t0)
comp("ripple_tap", 200, 200, N, [tap(0, 5), tap(5, 3)])

# 5 ── swipe_hint ─────────────────────────────────────────────────────────────
N = 180
def dot(keys_p, keys_o):
    return layer("finger", [gr("f", [el(44), fill(AQUA, 45), stroke(ABYSS, 4)])], N, p=an(keys_p), o=an(keys_o))
def trail(a, b, t0):
    return layer("trail", [gr("t", [sh(bez([a, b], c=False)), stroke(ABYSS, 6, 35), trim(an([(t0, 0, INOUT), (t0 + 50, 100, None)]))])], N,
                 o=an([(t0, 100, LIN), (t0 + 50, 100, LIN), (t0 + 65, 0, None)]))
comp("swipe_hint", 300, 300, N, [
    dot([(10, [220, 150, 0], INOUT), (60, [80, 150, 0], LIN), (99, [80, 150, 0], LIN), (100, [150, 220, 0], INOUT), (150, [150, 80, 0], None)],
        [(0, 0, EASE), (10, 100, LIN), (60, 100, EASE), (75, 0, LIN), (90, 0, EASE), (100, 100, LIN), (150, 100, EASE), (165, 0, None)]),
    trail((220, 150), (80, 150), 10),
    trail((150, 220), (150, 80), 100),
], markers=[(0, "horizontal_speed", 90), (90, "vertical_words", 90)])

# 6 ── bookmark_splash ────────────────────────────────────────────────────────
N = 36
bm = bez([(42, 28), (78, 28), (78, 92), (60, 78), (42, 92)])
def burst(n, total=6):
    ang = 2 * math.pi * n / total - math.pi / 2
    a = [60 + 24 * math.cos(ang), 58 + 24 * math.sin(ang), 0]
    b = [60 + 52 * math.cos(ang), 58 + 52 * math.sin(ang), 0]
    return layer("splash %d" % n, [gr("d", [el(9), fill(AQUA if n % 2 else ABYSS)])], N,
                 p=an([(6, [round(x, 2) for x in a], EASE), (28, [round(x, 2) for x in b], None)]),
                 s=an([(6, [0, 0, 100], EASE), (12, [100, 100, 100], EASE), (28, [0, 0, 100], None)]))
comp("bookmark_splash", 120, 120, N, [burst(n) for n in range(6)] + [
    layer("bookmark", [
        gr("fill", [sh(bm), fill(ABYSS, an([(0, 0, EASE), (10, 100, None)]))]),
        gr("outline", [sh(bm), stroke(ABYSS, 5)]),
    ], N, p=st([60, 60, 0]), a=st([60, 60, 0]),
          s=an([(0, [100, 100, 100], EASE), (8, [80, 80, 100], ([0.3, 1.6], [0.4, 0])), (24, [100, 100, 100], None)])),
], markers=[(0, "unsaved", 0), (35, "saved", 0)])

# 7 ── paper_boat ─────────────────────────────────────────────────────────────
N = 240
comp("paper_boat", 300, 220, N, [
    layer("front wave", [gr("w", [sh(wave(300, 3, 8, 172, 220, 0.5)), fill(LAGOON)])], N,
          p=an([(0, [-300, 0, 0], LIN), (N, [0, 0, 0], None)])),
    layer("boat", [
        gr("dot", [el(9), fill(KOI)], p=st([-19, 16])),
        gr("hull", [sh(bez([(-67, 0), (67, 0), (37, 34), (-37, 34)])), fill(ABYSS), stroke(ABYSS, 3)]),
        gr("mast", [sh(bez([(0, -66), (0, 0)], c=False)), stroke(ABYSS, 3)]),
        gr("sail", [sh(bez([(0, -66), (37, 0), (-37, 0)])), fill(WHITE), stroke(ABYSS, 3)]),
    ], N,
          p=an([(0, [150, 128, 0], INOUT), (120, [150, 118, 0], INOUT), (N, [150, 128, 0], None)]),
          r=an([(0, -4, INOUT), (120, 4, INOUT), (N, -4, None)])),
    layer("back wave", [gr("w", [sh(wave(300, 3, 10, 150, 220)), fill(AQUA)])], N,
          p=an([(0, [0, 0, 0], LIN), (N, [-300, 0, 0], None)])),
])

# 8 ── tide_complete ──────────────────────────────────────────────────────────
N = 180
def shimmer(y, w, t0):
    return layer("shimmer", [gr("s", [rc(w, 5, 2.5), fill(FOAM)])], N, p=st([200, y, 0]),
                 s=an([(t0, [0, 100, 100], EASE), (t0 + 20, [100, 100, 100], INOUT), (120, [100, 100, 100], INOUT), (150, [60, 100, 100], INOUT), (180, [100, 100, 100], None)]),
                 o=an([(t0, 0, EASE), (t0 + 20, 90, None)]))
def halo(t0):
    return layer("halo", [gr("h", [el(150), stroke(FOAM, 3)])], N, p=st([200, 190, 0]),
                 s=an([(t0, [100, 100, 100], EASE), (t0 + 60, [175, 175, 100], None)]),
                 o=an([(t0 - 1, 0, LIN), (t0, 60, EASE), (t0 + 60, 0, None)]))
comp("tide_complete", 400, 400, N, [
    shimmer(268, 110, 60), shimmer(284, 72, 68), shimmer(300, 40, 76),
    layer("water", [gr("w", [sh(wave(400, 3, 7, 0, 300)), fill(LAGOON)])], N,
          p=an([(0, [0, 420, 0], EASE), (44, [-120, 246, 0], EASE), (120, [-200, 246, 0], None)])),
    halo(60), halo(120),
    layer("sun", [gr("s", [el(150), fill(FOAM)])], N,
          p=an([(16, [200, 500, 0], EASE), (72, [200, 190, 0], None)])),
], markers=[(36, "haptic_success", 0), (120, "loop_start", 60)])

print("ok", sorted(os.listdir(OUT)))
