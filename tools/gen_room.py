# Draws the wall torch (4 flame frames) and its glow for the tower room.
# Run from the project folder:  python tools/gen_room.py
import math, random
import numpy as np
from PIL import Image

OUT = "art/room/"
W, H = 14, 30

def torch_frame(seed):
    rnd = random.Random(seed)
    img = np.zeros((H, W, 4), np.uint8)
    def put(x, y, c):
        if 0 <= x < W and 0 <= y < H:
            img[y, x] = (*c, 255)
    # wooden handle and iron bracket
    for y in range(14, 29):
        for x in range(6, 8):
            put(x, y, (92, 58, 34) if x == 6 else (120, 78, 44))
    for x in range(3, 11):
        put(x, 18, (60, 60, 66)); put(x, 19, (40, 40, 46))
    for x in range(4, 10):
        put(x, 13, (70, 70, 76)); put(x, 14, (50, 50, 56))
    # flame: a teardrop that wobbles
    sway = rnd.uniform(-1.2, 1.2)
    tall = rnd.uniform(9, 12)
    for y in range(0, 14):
        t = (13 - y) / tall          # 0 at the bottom of the flame, 1 at the tip
        if t > 1:
            continue
        width = 3.4 * math.sin(math.pi * min(1, t * 0.9 + 0.1)) * (1 - t * 0.5)
        cx = 7 + sway * t * t
        for x in range(W):
            d = abs(x + 0.5 - cx)
            if d < width:
                r = d / max(width, 0.01)
                if r < 0.4 and t < 0.6:
                    c = (255, 250, 210)
                elif r < 0.7 and t < 0.85:
                    c = (255, 200, 70)
                else:
                    c = (232, 110, 36)
                put(x, y, c)
    return img

for i in range(4):
    Image.fromarray(torch_frame(i * 3 + 1), "RGBA").save(OUT + f"torch{i + 1}.png")

# soft warm glow, drawn added on top of the wall
G = 96
glow = np.zeros((G, G, 4), np.uint8)
for y in range(G):
    for x in range(G):
        d = math.hypot(x - G / 2 + 0.5, y - G / 2 + 0.5) / (G / 2)
        a = max(0.0, 1 - d) ** 2
        glow[y, x] = (255, 170, 80, int(a * 255))
Image.fromarray(glow, "RGBA").save(OUT + "torch_glow.png")
print("done")
