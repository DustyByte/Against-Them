"""Bakes galaxy layouts for the Home backdrop: 4 sets of the 6 galaxies, each
well spread over the screen and clear of Umbra on every screen shape the game
stretches to (16:9 base, wider phones, 4:3 tablets). Prints them as GDScript
and draws a preview per set with the real art.

Positions are shares of the screen (x of width, y of height); sizes a share of
the screen height, as home_space.gd uses them. Paste the printed
GALAXY_LAYOUTS into Scripts/home_space.gd.

Run from the project folder (needs Pillow):
    python Tools/bake_galaxies.py <preview folder>"""
import math, os, random, sys
from PIL import Image, ImageDraw

GAL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Assets", "World Objects", "Galaxies", "galaxy_%d.png")
OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
SIZES = [Image.open(GAL % (i + 1)).size for i in range(6)]
UMBRA_C, UMBRA_R = (0.71, 0.53), 0.74 * 0.5 * 1.15   # centre (shares), radius (share of height)
ASPECTS = [16 / 9, 20 / 9]                           # width / height: phones; 4:3 drops any galaxy behind Umbra at runtime
WIDTH = (0.045, 0.07)


def boxes(layout, aspect):
    """Per galaxy: (cx, cy, half w, half h) in height units."""
    out = []
    for tex, x, y, w, _ in layout:
        tw, th = SIZES[tex]
        out.append((x * aspect, y, w / 2, w * th / tw / 2))
    return out


def valid(layout):
    # use the whole screen: at least two out past Umbra's left edge (its corners)
    if sum(1 for g in layout if g[1] > 0.62) < 2:
        return False
    for aspect in ASPECTS:
        ucx, ucy = UMBRA_C[0] * aspect, UMBRA_C[1]
        for cx, cy, hw, hh in boxes(layout, aspect):
            if cx - hw < 0.03 or cx + hw > aspect - 0.03 or cy - hh < 0.04 or cy + hh > 0.96:
                return False
            nx, ny = min(max(ucx, cx - hw), cx + hw), min(max(ucy, cy - hh), cy + hh)
            if math.hypot(nx - ucx, ny - ucy) < UMBRA_R + 0.03:
                return False
    return True


def score(layout):
    """Smallest gap between any two galaxies, or a galaxy and Umbra's edge, on
    the base 16:9 screen, with a small penalty for
    two galaxies lining up on the same height or column."""
    aspect = 16 / 9
    bx = boxes(layout, aspect)
    gaps = []
    for i in range(len(bx)):
        for j in range(i + 1, len(bx)):
            a, b = bx[i], bx[j]
            d = math.hypot(a[0] - b[0], a[1] - b[1])
            # lined up looks planned: count it as closer
            if abs(a[1] - b[1]) < 0.05 or abs(a[0] - b[0]) < 0.05:
                d *= 0.7
            gaps.append(d)
        ucx, ucy = UMBRA_C[0] * aspect, UMBRA_C[1]
        gaps.append((math.hypot(bx[i][0] - ucx, bx[i][1] - ucy) - UMBRA_R) * 2.2)
    return min(gaps)


def random_layout(rng):
    order = list(range(6))
    rng.shuffle(order)
    return [[t, rng.uniform(0.04, 0.96), rng.uniform(0.06, 0.94), rng.uniform(*WIDTH), rng.random() < 0.5] for t in order]


def improve(rng, layout, steps=3000):
    best, best_s = layout, score(layout)
    for s in range(steps):
        cand = [g[:] for g in best]
        g = rng.choice(cand)
        k = 0.08 * (1 - s / steps) + 0.005
        g[1] = min(max(g[1] + rng.gauss(0, k), 0.0), 1.0)
        g[2] = min(max(g[2] + rng.gauss(0, k), 0.0), 1.0)
        if valid(cand):
            sc = score(cand)
            if sc > best_s:
                best, best_s = cand, sc
    return best, best_s


rng = random.Random(2026)
found = []
tries = 0
while len(found) < 40 and tries < 400000:
    tries += 1
    lay = random_layout(rng)
    if valid(lay):
        found.append(improve(rng, lay))
found.sort(key=lambda f: -f[1])
# four good ones that don't look alike (centres differ)
sets = []
for lay, sc in found:
    sig = sorted((round(g[1], 1), round(g[2], 1)) for g in lay)
    if all(sum(math.hypot(a[0] - b[0], a[1] - b[1]) for a, b in zip(sig, s2)) > 1.2 for s2, _, _ in sets):
        sets.append((sig, lay, sc))
    if len(sets) == 4:
        break

print("const GALAXY_LAYOUTS: Array = [")
for _, lay, sc in sets:
    print("\t[   # smallest gap %.2f of the screen height" % sc)
    for t, x, y, w, f in sorted(lay, key=lambda g: g[0]):
        print("\t\t[%d, %.3f, %.3f, %.3f, %s]," % (t, x, y, w, "true" if f else "false"))
    print("\t],")
print("]")

# previews: each set on 16:9, with Umbra and the real art
for k, (_, lay, _) in enumerate(sets):
    for aspect, tag in [(16 / 9, "169"), (4 / 3, "43"), (20 / 9, "209")]:
        H = 450
        W = int(H * aspect)
        im = Image.new("RGB", (W, H), (4, 8, 18))
        d = ImageDraw.Draw(im)
        ux, uy, ur = UMBRA_C[0] * W, UMBRA_C[1] * H, 0.37 * H
        d.ellipse((ux - ur, uy - ur, ux + ur, uy + ur), fill=(10, 40, 110))
        for t, x, y, w, f in lay:
            art = Image.open(GAL % (t + 1)).convert("RGBA")
            if f:
                art = art.transpose(Image.FLIP_LEFT_RIGHT)
            pw = int(w * H * 1.6)   # drawn a bit bigger here so they're easy to see
            art = art.resize((pw, int(pw * art.height / art.width)), Image.LANCZOS)
            im.paste(art, (int(x * W - art.width / 2), int(y * H - art.height / 2)), art)
        im.save(os.path.join(OUT, f"set{k + 1}_{tag}.png"))
