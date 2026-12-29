#!/usr/bin/env python3
"""Sable Fruits asset cutter: green-screen flood fill + slicing (Pillow + NumPy)."""
import os
from collections import deque

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets")
RAW = os.path.join(ASSETS, "raw")


def green_matte(path: str) -> np.ndarray:
    """Return RGBA float array with outer green background removed and despilled."""
    img = Image.open(path).convert("RGB")
    arr = np.asarray(img).astype(np.float32)
    h, w, _ = arr.shape
    r = arr[:, :, 0]
    g = arr[:, :, 1]
    b = arr[:, :, 2]
    mx = np.maximum(r, b)
    excess = g - mx
    green = (excess > 24.0).astype(np.uint8)

    visited = np.zeros((h, w), dtype=bool)
    dq = deque()
    for x in range(w):
        for y in (0, h - 1):
            if green[y, x] and not visited[y, x]:
                visited[y, x] = True
                dq.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if green[y, x] and not visited[y, x]:
                visited[y, x] = True
                dq.append((y, x))
    while dq:
        y, x = dq.popleft()
        if y > 0 and green[y - 1, x] and not visited[y - 1, x]:
            visited[y - 1, x] = True
            dq.append((y - 1, x))
        if y + 1 < h and green[y + 1, x] and not visited[y + 1, x]:
            visited[y + 1, x] = True
            dq.append((y + 1, x))
        if x > 0 and green[y, x - 1] and not visited[y, x - 1]:
            visited[y, x - 1] = True
            dq.append((y, x - 1))
        if x + 1 < w and green[y, x + 1] and not visited[y, x + 1]:
            visited[y, x + 1] = True
            dq.append((y, x + 1))

    alpha = np.where(visited, 0.0, 1.0)
    near = np.zeros((h, w), dtype=bool)
    near[1:, :] |= visited[:-1, :]
    near[:-1, :] |= visited[1:, :]
    near[:, 1:] |= visited[:, :-1]
    near[:, :-1] |= visited[:, 1:]
    soft = near & (~visited) & (excess > 2.0)
    soft_a = np.clip(1.0 - excess / 26.0, 0.0, 1.0)
    alpha = np.where(soft, np.minimum(alpha, soft_a), alpha)
    alpha = np.where((~visited) & (excess > 34.0) & soft, 0.0, alpha)

    g2 = np.minimum(g, mx * 1.05 + 4.0)
    g = np.where(excess > 0.0, g2, g)

    out = np.zeros((h, w, 4), dtype=np.float32)
    out[:, :, 0] = r
    out[:, :, 1] = g
    out[:, :, 2] = b
    out[:, :, 3] = alpha * 255.0
    return out


def to_image(rgba: np.ndarray) -> Image.Image:
    return Image.fromarray(np.clip(rgba, 0, 255).astype(np.uint8), "RGBA")


def crop_pad(img: Image.Image, pad: int = 0) -> Image.Image:
    a = np.asarray(img)[:, :, 3]
    ys, xs = np.where(a > 10)
    if len(xs) == 0:
        return img
    x0 = max(0, int(xs.min()) - pad)
    y0 = max(0, int(ys.min()) - pad)
    x1 = min(img.width, int(xs.max()) + 1 + pad)
    y1 = min(img.height, int(ys.max()) + 1 + pad)
    return img.crop((x0, y0, x1, y1))


def connected_components(mask: np.ndarray, min_area: int = 200):
    h, w = mask.shape
    seen = np.zeros((h, w), dtype=bool)
    comps = []
    for sy in range(0, h, 2):
        for sx in range(0, w, 2):
            if not mask[sy, sx] or seen[sy, sx]:
                continue
            dq = deque([(sy, sx)])
            seen[sy, sx] = True
            minx = maxx = sx
            miny = maxy = sy
            area = 0
            while dq:
                y, x = dq.popleft()
                area += 1
                if x < minx: minx = x
                if x > maxx: maxx = x
                if y < miny: miny = y
                if y > maxy: maxy = y
                for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
                    if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True
                        dq.append((ny, nx))
            if area >= min_area:
                comps.append((minx, miny, maxx, maxy, area))
    comps.sort(key=lambda c: -c[4])
    return comps


def process_logo():
    rgba = green_matte(os.path.join(RAW, "logo_raw.jpg"))
    img = to_image(rgba)
    img = crop_pad(img, 24)
    side = max(img.width, img.height) + 48
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.paste(img, ((side - img.width) // 2, (side - img.height) // 2), img)
    canvas.thumbnail((1024, 1024), Image.LANCZOS)
    canvas.save(os.path.join(ASSETS, "logo.png"))
    print("logo.png", canvas.size)


def process_icon():
    img = Image.open(os.path.join(RAW, "icon_raw.jpg")).convert("RGB")
    side = min(img.width, img.height)
    img = img.crop(((img.width - side) // 2, (img.height - side) // 2, (img.width + side) // 2, (img.height + side) // 2))
    img = img.resize((512, 512), Image.LANCZOS)
    img.save(os.path.join(ASSETS, "icon.png"))
    print("icon.png 512x512")


def process_hotbar():
    raw = Image.open(os.path.join(RAW, "hotbar_raw.jpg")).convert("RGBA")
    raw.save(os.path.join(ASSETS, "hotbar_raw.png"))
    rgb = np.asarray(raw.convert("RGB")).astype(np.float32)
    lum = rgb[:, :, 0] * 0.299 + rgb[:, :, 1] * 0.587 + rgb[:, :, 2] * 0.114
    dark = lum < 105.0
    h, w = dark.shape
    comps = connected_components(dark, max(400, int(h * w * 0.004)))
    # Keep up to 4 largest blocks, then order left -> right.
    blocks = sorted(comps[:4], key=lambda c: c[0])
    img = to_image(green_matte(os.path.join(RAW, "hotbar_raw.jpg")))
    names = ["slot_melee.png", "icon_flame_fruit.png", "slot_empty.png", "slot_more.png"]
    crops = []
    for c in blocks:
        x0, y0, x1, y1, _ = c
        pad = 3
        bx0 = max(0, x0 - pad)
        by0 = max(0, y0 - pad)
        bx1 = min(img.width, x1 + 1 + pad)
        by1 = min(img.height, y1 + 1 + pad)
        # Make the crop square around the detected block.
        side = max(bx1 - bx0, by1 - by0)
        cx = (bx0 + bx1) // 2
        cy = (by0 + by1) // 2
        sx0 = max(0, cx - side // 2)
        sy0 = max(0, cy - side // 2)
        sx1 = min(img.width, sx0 + side)
        sy1 = min(img.height, sy0 + side)
        crops.append(img.crop((sx0, sy0, sx1, sy1)))
    if len(crops) != 4:
        print("hotbar fallback equal split, found", len(crops))
        crops = []
        w4 = img.width // 4
        for i in range(4):
            crops.append(img.crop((i * w4, 0, (i + 1) * w4, img.height)))
    for i, b in enumerate(crops[:4]):
        b = b.resize((256, 256), Image.LANCZOS)
        b.save(os.path.join(ASSETS, names[i]))
        print("saved", names[i], b.size)


def process_chubrik():
    raw = Image.open(os.path.join(RAW, "chubrik_raw.jpg")).convert("RGBA")
    raw.save(os.path.join(ASSETS, "chubrik_raw.png"))
    img = to_image(green_matte(os.path.join(RAW, "chubrik_raw.jpg")))
    a = np.asarray(img)[:, :, 3]
    mask = a > 40
    ys, xs = np.where(mask)
    if len(xs) == 0:
        print("chubrik empty matte")
        return
    xmin, xmax = int(xs.min()), int(xs.max())
    ymin, ymax = int(ys.min()), int(ys.max())
    sub = mask[ymin:ymax + 1, xmin:xmax + 1]
    col = sub.sum(axis=0).astype(np.float32)
    max_col = float(col.max()) if col.size else 0.0
    # Central body = contiguous columns around the peak whose height is close to full.
    peak = int(np.argmax(col))
    thresh = max_col * 0.60
    bx0 = peak
    while bx0 > 0 and col[bx0 - 1] >= thresh:
        bx0 -= 1
    bx1 = peak
    while bx1 < col.size - 1 and col[bx1 + 1] >= thresh:
        bx1 += 1
    body_x0 = xmin + bx0
    body_x1 = xmin + bx1
    # Safety: body should not swallow the whole sprite if hands are close; keep at least 18% side margins.
    width = xmax - xmin + 1
    max_body_w = int(width * 0.80)
    if body_x1 - body_x0 + 1 > max_body_w:
        cx = (body_x0 + body_x1) // 2
        body_x0 = cx - max_body_w // 2
        body_x1 = cx + max_body_w // 2
    body_region = np.zeros_like(a)
    body_region[ymin:ymax + 1, body_x0:body_x1 + 1] = a[ymin:ymax + 1, body_x0:body_x1 + 1]
    body = Image.fromarray(np.dstack([np.asarray(img)[:, :, :3], body_region]).astype(np.uint8), "RGBA")
    body = crop_pad(body, 8)
    body.save(os.path.join(ASSETS, "chubrik_body.png"))
    print("saved chubrik_body.png", body.size, "body_x", body_x0, body_x1, "bbox", xmin, xmax)
    left_region = np.zeros_like(a)
    if body_x0 > xmin:
        left_region[ymin:ymax + 1, xmin:body_x0] = a[ymin:ymax + 1, xmin:body_x0]
    right_region = np.zeros_like(a)
    if body_x1 < xmax:
        right_region[ymin:ymax + 1, body_x1 + 1:xmax + 1] = a[ymin:ymax + 1, body_x1 + 1:xmax + 1]
    base_rgb = np.asarray(img)[:, :, :3]

    def save_region(region, name):
        part = Image.fromarray(np.dstack([base_rgb, region]).astype(np.uint8), "RGBA")
        part = crop_pad(part, 4)
        if part.width <= 1 or part.height <= 1:
            part = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        part.save(os.path.join(ASSETS, name))
        print("saved", name, part.size)

    save_region(left_region, "chubrik_hand_l.png")
    save_region(right_region, "chubrik_hand_r.png")


def main():
    os.makedirs(ASSETS, exist_ok=True)
    process_logo()
    process_icon()
    process_hotbar()
    process_chubrik()
    print("ASSETS DONE")


if __name__ == "__main__":
    main()
