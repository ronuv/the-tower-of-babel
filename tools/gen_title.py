# Draws the title screen layers as small pixel art (shown at 3x in Godot).
# Run from the project folder:  python tools/gen_title.py
# Needs Pillow and numpy. Every layer is saved to art/title/.
import math, random
import numpy as np
from PIL import Image

random.seed(7)
OUT = "art/title/"
W, H = 384, 648          # the tall scene: the camera pans from the bottom to the top
GROUND = 612             # where the tower stands

BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0

def sky_color(y):
    t = y / H                       # 0 at the top, 1 at the horizon
    top = np.array([62, 118, 196]); mid = np.array([120, 172, 228]); low = np.array([214, 230, 238])
    if t < 0.6:
        c = top + (mid - top) * (t / 0.6)
    else:
        c = mid + (low - mid) * ((t - 0.6) / 0.4)
    return c

def save(arr, name):
    Image.fromarray(arr.astype(np.uint8), "RGBA").save(OUT + name)

# ---------- sky (tall gradient, banded like pixel art) ----------
sky = np.zeros((H, W, 4), np.uint8)
for y in range(H):
    for x in range(W):
        # quantize to bands with a little ordered dithering between them
        c0 = sky_color(y); c1 = sky_color(min(H - 1, y + 12))
        c = c1 if BAYER[y % 4, x % 4] < ((y % 12) / 12.0) else c0
        sky[y, x, :3] = (c // 4) * 4
        sky[y, x, 3] = 255
save(sky, "sky.png")

# ---------- hills, ground and the tower ----------
STONE = [np.array(c) for c in [(52, 46, 46), (92, 84, 80), (138, 128, 116), (180, 168, 150), (214, 202, 180), (236, 226, 204)]]
scene = np.zeros((H, W, 4), np.uint8)

def put(x, y, c, a=255):
    if 0 <= x < W and 0 <= y < H:
        scene[y, x, :3] = c
        scene[y, x, 3] = a

def haze(c, y, amount):
    s = sky_color(y)
    return (np.array(c) * (1 - amount) + s * amount).astype(int)

# far hills: two pale ranges near the horizon
for layer, (base, amp, col, h_amt) in enumerate([(586, 14, (150, 160, 170), 0.55), (598, 8, (176, 162, 128), 0.35)]):
    ph = random.random() * 10
    for x in range(W):
        top = int(base - amp * (0.6 * math.sin(x / 37 + ph) + 0.4 * math.sin(x / 13 + ph * 2)) - amp * 0.3)
        for y in range(top, GROUND + 4):
            put(x, y, haze(col, y, h_amt))

# ground: sandy plain of Shinar
for y in range(GROUND - 4, H):
    for x in range(W):
        t = (y - GROUND + 4) / (H - GROUND + 4)
        c = np.array([206, 182, 132]) * (1 - t * 0.25)
        n = random.random()
        if n < 0.08: c = c * 0.86
        elif n < 0.12: c = c * 1.06
        put(x, y, np.clip(c, 0, 255).astype(int))
# a dirt road to the tower door
for y in range(GROUND, H):
    t = (y - GROUND) / (H - GROUND)
    half = int(10 + t * 40)
    for x in range(192 - half, 192 + half):
        if random.random() < 0.85:
            put(x, y, (184, 158, 112))

# the tower: tiers that get narrower and shorter the higher they go
cx = 192
y_bottom = GROUND
tier = 0
half_w = 124.0
tier_h = 40.0
tiers = []
while y_bottom > -10:
    y_top = int(y_bottom - tier_h)
    tiers.append((tier, y_top, int(y_bottom), half_w))
    y_bottom = y_top
    half_w = half_w * 0.925 + 0.6
    tier_h = max(14.0, tier_h * 0.93)
    tier += 1

# ground shadow on the left side of the tower (sun is up and to the right)
for y in range(GROUND - 2, GROUND + 12):
    d = y - GROUND + 2
    for x in range(int(cx - 124 - 46 + d * 2), int(cx - 60 - d * 4)):
        if 0 <= x < W and scene[y, x, 3]:
            scene[y, x, :3] = (scene[y, x, :3] * 0.74).astype(np.uint8)

def shade_index(light, x, y):
    # light 0..1 -> one of the stone colours, with ordered dithering between steps
    v = light * (len(STONE) - 2) + 0.5
    i = int(v); f = v - i
    # dither only in the middle of a step, so most stone is flat colour
    if f > 0.7 or (f > 0.35 and BAYER[y % 4, x % 4] < (f - 0.35) / 0.35):
        i += 1
    return max(0, min(len(STONE) - 1, i))

for (t, y_top, y_bot, hw) in tiers:
    hw_i = int(hw)
    height = y_bot - y_top
    ledge = max(2, int(height * 0.1))
    # how far up it is: higher tiers fade into the blue haze
    alt = 1.0 - y_bot / GROUND
    fade = min(0.97, max(0.0, (alt - 0.05) / 0.85) ** 1.1 * 1.05)
    # arch windows: spaced around the drum, by arc length
    arch_h = int(height * 0.5)
    arch_top = y_top + ledge + int(height * 0.18)
    for x in range(cx - hw_i, cx + hw_i + 1):
        u = (x - cx) / hw
        u = max(-1.0, min(1.0, u))
        ang = math.asin(u)
        arc = ang * hw
        light = 0.18 + 0.62 * (0.5 + 0.5 * math.sin(ang + 0.5)) + 0.12 * (1 - abs(u))
        light *= (1 - 0.35 * abs(u) ** 6)
        for y in range(y_top + ledge, y_bot):
            ci = shade_index(light, x, y)
            row = (y - y_top) // 4
            # mortar lines between courses of stone, joints staggered per course
            if (y - y_top) % 4 == 0 or int(arc + (row % 2) * 4) % 8 == 0:
                ci = max(0, ci - 1)
            c = STONE[ci]
            # arches
            spacing = max(10, hw * 0.28)
            k = (arc + 0.5 * spacing + t * 5.3) % spacing
            aw = 3.2 * math.cos(ang)       # narrower near the edges
            if aw > 0.8 and abs(k - spacing / 2) < aw and arch_top <= y < arch_top + arch_h and abs(u) < 0.93:
                dx = abs(k - spacing / 2) / aw
                if y - arch_top > aw * 1.1 or (y - arch_top) >= aw * 1.1 * (1 - math.sqrt(max(0, 1 - dx * dx))):
                    c = np.array([40, 34, 38]) if dx < 0.75 else STONE[1]
            put(x, y, haze(c, y, fade))
        # outline on the far left/right edge
    for y in range(y_top + ledge, y_bot):
        put(cx - hw_i, y, haze(STONE[0], y, fade))
        put(cx + hw_i, y, haze(STONE[1], y, fade))
    # the walkway ledge on top of the tier sticks out a little
    lw = hw + 3
    for x in range(int(cx - lw), int(cx + lw) + 1):
        u = max(-1, min(1, (x - cx) / lw))
        light = 0.55 + 0.4 * u
        for j in range(ledge):
            y = y_top + j
            ci = 4 if j == 0 else shade_index(light * 0.8, x, y)
            if x <= cx - lw + 1:
                ci = 1
            put(x, y, haze(STONE[ci], y, fade))
        # shadow under the ledge
        put(x, y_top + ledge, haze(STONE[0], y_top + ledge, fade))
    # a big door on the ground floor
    if t == 0:
        for y in range(y_bot - 26, y_bot):
            for x in range(cx - 9, cx + 10):
                dx = abs(x - cx) / 9.5
                dy = (y - (y_bot - 26))
                if dy > 9 or dy >= 9 * (1 - math.sqrt(max(0, 1 - dx * dx))):
                    put(x, y, (30, 24, 26) if dx < 0.8 else STONE[1])

save(scene, "tower.png")

# ---------- clouds ----------
def cloud(w, h, seed, name):
    rnd = random.Random(seed)
    img = np.zeros((h, w, 4), np.uint8)
    blobs = []
    n = max(3, w // 12)
    for i in range(n):
        bx = rnd.uniform(w * 0.15, w * 0.85)
        r = rnd.uniform(h * 0.25, h * 0.48) * (1 - abs(bx - w / 2) / w)
        by = h - r - rnd.uniform(1, 3)
        blobs.append((bx, by, r))
    for y in range(h):
        for x in range(w):
            inside = None
            for (bx, by, r) in blobs:
                d = math.hypot(x - bx, (y - by) * 1.15)
                if d < r and y < h - 2:
                    nx, ny = (x - bx) / r, (y - by) / r
                    lit = 0.5 + 0.5 * (nx * 0.5 - ny * 0.8)
                    inside = max(inside or 0, lit)
            if inside is not None:
                if inside > 0.62 - BAYER[y % 4, x % 4] * 0.08:
                    c = (255, 255, 255)
                elif inside > 0.35 - BAYER[y % 4, x % 4] * 0.08:
                    c = (226, 234, 244)
                else:
                    c = (192, 204, 224)
                img[y, x] = (*c, 255)
    Image.fromarray(img, "RGBA").save(OUT + name)

cloud(110, 34, 1, "cloud1.png")
cloud(80, 28, 2, "cloud2.png")
cloud(56, 20, 3, "cloud3.png")
cloud(140, 40, 4, "cloud4.png")
cloud(40, 16, 5, "cloud5.png")

# ---------- sun ----------
S = 40
sun = np.zeros((S, S, 4), np.uint8)
for y in range(S):
    for x in range(S):
        d = math.hypot(x - S / 2 + 0.5, y - S / 2 + 0.5)
        if d < 8:
            sun[y, x] = (255, 248, 214, 255)
        elif d < 10:
            sun[y, x] = (255, 236, 170, 255)
        elif d < 19 and BAYER[y % 4, x % 4] < (19 - d) / 22:
            sun[y, x] = (255, 244, 200, 150)
Image.fromarray(sun, "RGBA").save(OUT + "sun.png")

# ---------- a bird, two wing frames ----------
for i, rows in enumerate([["X.....X", ".X...X.", "..XXX.."], [".......", "XXX.XXX", "...X..."]]):
    b = np.zeros((3, 7, 4), np.uint8)
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch == "X":
                b[y, x] = (44, 40, 52, 255)
    Image.fromarray(b, "RGBA").save(OUT + f"bird{i + 1}.png")

print("done:", len(tiers), "tiers")
