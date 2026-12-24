#!/usr/bin/env python3
"""Generate every procedural texture used by HALLS OF POWER.

No Pillow needed: arrays are built with numpy and written through a tiny PNG encoder.
Run:  python3 tools/gen_textures.py
All textures are deliberately tiny (64px tiles, 512x256 sky) and use saturated
late-90s colour palettes.  They are imported with nearest-neighbour filtering by Godot.
"""
import os, struct, zlib
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX = os.path.join(ROOT, "assets", "textures")
os.makedirs(TEX, exist_ok=True)
rng = np.random.default_rng(1999)


def save_png(name, arr):
    """arr: HxWx3 or HxWx4 uint8."""
    arr = np.asarray(arr, dtype=np.uint8)
    h, w = arr.shape[:2]
    if arr.shape[2] == 3:
        ctype = 2
    else:
        ctype = 6
    raw = b"".join(b"\x00" + arr[y].tobytes() for y in range(h))
    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xffffffff)
    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, ctype, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    with open(os.path.join(TEX, name), "wb") as f:
        f.write(png)
    print("wrote", name, arr.shape)


def c(rgb, mul=1.0):
    return np.clip(np.array(rgb, dtype=float) * mul, 0, 255)


def noise2(h, w, amp, seed):
    r = np.random.default_rng(seed)
    return r.normal(0, amp, (h, w, 1))


def fill(h, w, rgb):
    return np.ones((h, w, 3), dtype=float) * np.array(rgb, dtype=float)


def checker(h, w, a, b, size):
    yy, xx = np.mgrid[0:h, 0:w]
    m = ((yy // size + xx // size) % 2)[..., None]
    return np.where(m == 0, np.array(a, float), np.array(b, float))


def add_noise(img, amp, seed):
    return np.clip(img + noise2(img.shape[0], img.shape[1], amp, seed), 0, 255)


# ---------------------------------------------------------------- floors
# linoleum: mint & cream checker with dark seams and scuffs
img = checker(64, 64, (146, 202, 176), (236, 220, 166), 16)
yy, xx = np.mgrid[0:64, 0:64]
seams = ((yy % 16 == 0) | (xx % 16 == 0))[..., None]
img = np.where(seams, np.array([74, 120, 104], float), img)
img = add_noise(img, 7, 1)
for _ in range(10):
    x, y = rng.integers(0, 60, 2)
    img[y:y + rng.integers(1, 3), x:x + rng.integers(3, 9)] *= 0.86
save_png("floor_linoleum.png", img)

# classroom wood floor
img = fill(64, 64, (158, 96, 48))
for p in range(0, 64, 16):
    img[:, p:p + 16] = c((162, 98, 48), 0.9 + 0.14 * rng.random())
    img[:, p:p + 1] = c((92, 55, 30))
    yy = np.arange(64)
    grain = (np.sin((yy[:, None] * 0.42 + np.arange(16)[None, :] * 0.6) + p) * 8)[..., None]
    img[:, p:p + 16] += grain
    for j in range(2):
        sx = rng.integers(p + 2, p + 14)
        sy = rng.integers(0, 56)
        img[sy:sy + 2, sx:sx + 1] = c((94, 58, 32))
img += noise2(64, 64, 6, 2)
save_png("floor_wood.png", np.clip(img, 0, 255))

# ceramic cafeteria tile (white / sky blue diamond)
img = checker(64, 64, (220, 230, 220), (122, 180, 190), 16)
yy, xx = np.mgrid[0:64, 0:64]
img = np.where(((yy % 16 == 0) | (xx % 16 == 0))[..., None], c((82, 116, 122)), img)
save_png("floor_tile_blue.png", add_noise(img, 5, 3))

# gym hardwood court: varnish + court lines
img = fill(64, 64, (206, 152, 78))
for p in range(0, 64, 8):
    img[:, p:p + 8] = c((208, 152, 78), 0.88 + 0.2 * rng.random())
    img[:, p:p + 1] = c((120, 78, 36))
img += noise2(64, 64, 5, 4)
img[30:33, :] = c((248, 246, 232))
img[:, 30:33] = c((190, 40, 40))
save_png("floor_gym.png", np.clip(img, 0, 255))

# carpet (library / admin) diamond weave
img = checker(64, 64, (72, 100, 128), (62, 88, 118), 8)
yy, xx = np.mgrid[0:64, 0:64]
diag = ((xx + yy) % 16 < 2)[..., None]
img = np.where(diag, c((104, 134, 160)), img)
save_png("floor_carpet.png", add_noise(img, 9, 5))

# grass: clumpy two-scale variation + darker/lighter blades (reads as lawn, not static)
img = fill(64, 64, (58, 136, 52))
img += noise2(64, 64, 16, 20)
img += noise2(64, 64, 8, 9)
img = add_noise(img, 8, 5)
for _ in range(160):
    x, y = rng.integers(0, 64, 2)
    col = c((44, 112, 44)) if rng.random() < 0.55 else c((126, 186, 78))
    img[y:y + rng.integers(1, 3), x:x + 1] = col
save_png("floor_grass.png", np.clip(img, 0, 255))

# asphalt
img = fill(64, 64, (88, 96, 108))
img = add_noise(img, 16, 7)
for _ in range(16):
    x, y = rng.integers(0, 62, 2)
    img[y, x:x + rng.integers(2, 5)] = c((150, 154, 160))
    img[y + 1, x + 1:x + 3] = c((68, 72, 80))
save_png("floor_asphalt.png", np.clip(img, 0, 255))

# ---------------------------------------------------------------- walls
# plaster (warm cream, faint vertical stain)
img = fill(64, 64, (222, 196, 150))
img += noise2(64, 64, 5, 8)
yy, xx = np.mgrid[0:64, 0:64]
band = (np.sin(yy * 0.12 + 1.3) * 3 + np.cos(xx * 0.09) * 2)[..., None]
img += band
save_png("wall_plaster.png", np.clip(img, 0, 255))

# pale blue plaster (upper floors)
img = fill(64, 64, (150, 190, 214))
img += noise2(64, 64, 5, 18)
img += (np.sin(yy * 0.11) * 3)[..., None]
save_png("wall_plaster_blue.png", np.clip(img, 0, 255))

# brick
img = fill(64, 64, (140, 64, 46))
brick_cols = [(190, 84, 56), (170, 68, 48), (204, 100, 64), (156, 74, 54)]
for row in range(8):
    off = 8 if row % 2 else 0
    for col in range(-1, 5):
        x0 = col * 16 + off
        colr = brick_cols[rng.integers(0, len(brick_cols))]
        img[row * 8 + 1:row * 8 + 8, max(0, x0 + 1):min(64, x0 + 16)] = colr
img[(yy % 8 == 0) | ((xx + (yy // 8 % 2) * 8) % 16 == 0)] = c((214, 194, 162))
save_png("wall_brick.png", np.clip(add_noise(img, 7, 9), 0, 255))

# white/teal tile wall
img = checker(64, 64, (218, 236, 226), (150, 208, 206), 16)
img = np.where(((yy % 16 == 0) | (xx % 16 == 0))[..., None], c((86, 128, 132)), img)
save_png("wall_tile.png", add_noise(img, 4, 10))

# locker / painted metal
img = fill(64, 64, (188, 198, 210))
for i in range(64):
    img[:, i] += (np.sin(i * 0.9) * 6 + rng.normal(0, 3))
img += noise2(64, 64, 5, 11)
save_png("metal.png", np.clip(img, 0, 255))

# ceiling tiles
img = checker(32, 32, (232, 232, 220), (216, 218, 206), 16)
img = add_noise(img, 5, 12)
img[0:2, :] = c((150, 150, 140)); img[:, 0:2] = c((150, 150, 140))
save_png("ceiling.png", np.clip(img, 0, 255))

# wood trim / panel (warm)
img = fill(64, 64, (140, 88, 48))
for i in range(0, 64, 4):
    img[:, i] = c((110, 66, 34))
img += noise2(64, 64, 8, 13)
save_png("wood.png", np.clip(img, 0, 255))

# fabric weave (used as multiplicative detail on vertex-coloured models)
img = fill(32, 32, (238, 238, 238))
yy, xx = np.mgrid[0:32, 0:32]
weave = ((xx + yy) % 2) * 10 + ((xx % 4 == 0) | (yy % 4 == 0)) * -14
img += weave[..., None] + noise2(32, 32, 7, 14)
save_png("fabric.png", np.clip(img, 0, 255))

# soft panel / paper (for art, posters)
img = fill(32, 32, (246, 240, 224))
img += noise2(32, 32, 6, 15)
save_png("paper.png", np.clip(img, 0, 255))

# ---------------------------------------------------------------- FX sprites
def radial(size, fn):
    yy, xx = np.mgrid[0:size, 0:size]
    cx = cy = (size - 1) / 2
    r = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / (size / 2)
    return np.clip(fn(r), 0, 1)


def rgba_white(alpha):
    h, w = alpha.shape
    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[..., :3] = 255
    out[..., 3] = (np.clip(alpha, 0, 1) * 255).astype(np.uint8)
    return out

save_png("fx_spark.png", rgba_white(radial(32, lambda r: np.clip(1 - r, 0, 1) ** 2.2)))
save_png("fx_glow.png", rgba_white(radial(32, lambda r: np.clip(1 - r, 0, 1) ** 1.1)))
ring = radial(64, lambda r: np.exp(-((r - 0.78) / 0.09) ** 2))
ring = np.maximum(ring, radial(64, lambda r: np.clip(1 - r * 2.5, 0, 1) * 0.25))
save_png("fx_ring.png", rgba_white(ring))
# crescent slash: bright arc across image
yy, xx = np.mgrid[0:64, 0:64]
u = (xx - 32) / 32.0
v = (yy - 32) / 32.0
r = np.sqrt((u + 0.1) ** 2 + v ** 2)
ang = np.arctan2(v, u + 0.1)
arc = np.exp(-((r - 0.74) / 0.12) ** 2) * np.clip(1 - np.abs(ang) / 1.15, 0, 1) ** 0.6
save_png("fx_slash.png", rgba_white(arc))
# soft blob shadow
sh = radial(32, lambda r: np.clip(1 - r, 0, 1) ** 1.6) * 0.62
out = np.zeros((32, 32, 4), dtype=np.uint8)
out[..., 3] = (sh * 255).astype(np.uint8)
save_png("fx_blob.png", out)

# ---------------------------------------------------------------- sky panorama
W, H = 512, 256
yy, xx = np.mgrid[0:H, 0:W]
v = yy / (H - 1)
sky_top = np.array([52, 122, 214], float)
sky_mid = np.array([124, 186, 236], float)
sky_low = np.array([206, 236, 242], float)
horizon = np.array([246, 224, 186], float)
img = np.zeros((H, W, 3), dtype=float)
for y in range(H):
    t = y / (H - 1)
    if t < 0.42:
        a = t / 0.42
        col = sky_top * (1 - a) + sky_mid * a
    elif t < 0.62:
        a = (t - 0.42) / 0.20
        col = sky_mid * (1 - a) + sky_low * a
    else:
        a = min(1.0, (t - 0.62) / 0.08)
        col = sky_low * (1 - a) + horizon * a
    img[y, :, :] = col
# puffy pixel clouds (layered blobs)
for _ in range(26):
    cx = rng.integers(0, W)
    cy = rng.integers(40, 150)
    w = rng.integers(16, 46)
    h = rng.integers(5, 12)
    for k in range(4):
        ox = rng.integers(-w // 2, w // 2)
        oy = rng.integers(-h // 2, h // 2)
        x0, x1 = cx + ox - w // 2, cx + ox + w // 2
        y0, y1 = cy + oy - h // 2, cy + oy + h // 2
        xs = np.arange(x0, x1) % W
        y0c, y1c = max(0, y0), min(H, y1)
        if y1c <= y0c:
            continue
        col = np.array([250, 250, 244], float)
        img[y0c:y1c, xs] = img[y0c:y1c, xs] * 0.12 + col * 0.88
# sun
sx, sy = 380, 70
d = np.sqrt((xx - sx) ** 2 + (yy - sy) ** 2)
glow = np.exp(-(d / 42.0) ** 2)[..., None]
img = img * (1 - glow * 0.65) + np.array([255, 244, 190], float) * glow * 0.65 + np.array([255, 240, 170], float) * (d < 16)[..., None] * 0.7
save_png("sky.png", np.clip(img, 0, 255))

# emissive-ish light panel / window pane texture
img = checker(32, 32, (226, 244, 255), (200, 232, 250), 16)
save_png("window_pane.png", img)

print("textures done")
