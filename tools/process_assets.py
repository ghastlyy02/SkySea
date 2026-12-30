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
    raw_rgb_img = Image.open(os.path.join(RAW, "hotbar_raw.jpg")).convert("RGB")
    raw = raw_rgb_img.convert("RGBA")
    raw.save(os.path.join(ASSETS, "hotbar_raw.png"))
    rgb = np.asarray(raw_rgb_img).astype(np.float32)
    lum = rgb[:, :, 0] * 0.299 + rgb[:, :, 1] * 0.587 + rgb[:, :, 2] * 0.114
    dark = lum < 105.0
    h, w = dark.shape
    comps = connected_components(dark, max(400, int(h * w * 0.004)))
    # Keep up to 4 largest blocks, then order left -> right.
    blocks = sorted(comps[:4], key=lambda c: c[0])
    names = ["slot_melee.png", "icon_flame_fruit.png", "slot_empty.png", "slot_more.png"]
    boxes = []
    if len(blocks) == 4:
        for c in blocks:
            boxes.append((c[0], c[1], c[2] + 1, c[3] + 1))
    else:
        print("hotbar fallback equal split, found", len(blocks))
        w4 = raw.width // 4
        for i in range(4):
            boxes.append((i * w4, 0, (i + 1) * w4, raw.height))
    r_ch = rgb[:, :, 0]
    g_ch = rgb[:, :, 1]
    b_ch = rgb[:, :, 2]
    mx_ch = np.maximum(np.maximum(r_ch, g_ch), b_ch)
    mn_ch = np.minimum(np.minimum(r_ch, g_ch), b_ch)
    # Flame fruit: cut out only saturated orange/yellow/red pixels (no black square / gray frame).
    flame_mask = (r_ch > 105.0) & ((r_ch - b_ch) > 48.0) & (r_ch >= g_ch * 0.92) & (g_ch > b_ch * 0.55)
    # White/light foreground for the fist and «...» dots: bright, low-saturation pixels.
    light_mask = (lum > 120.0) & ((mx_ch - mn_ch) < 45.0)
    for i, (x0, y0, x1, y1) in enumerate(boxes[:4]):
        name = names[i]
        if i == 2:
            Image.new("RGBA", (256, 256), (0, 0, 0, 0)).save(os.path.join(ASSETS, name))
            print("saved", name, (256, 256))
            continue
        fx0 = max(0, x0 - 2)
        fy0 = max(0, y0 - 2)
        fx1 = min(w, x1 + 2)
        fy1 = min(h, y1 + 2)
        mask = flame_mask if i == 1 else light_mask
        sub_mask = mask[fy0:fy1, fx0:fx1]
        sub_rgb = rgb[fy0:fy1, fx0:fx1]
        alpha = np.where(sub_mask, 255.0, 0.0)
        arr = np.clip(np.dstack([sub_rgb, alpha]), 0, 255).astype(np.uint8)
        part = Image.fromarray(arr, "RGBA")
        part = crop_pad(part, 6)
        if part.width <= 1 or part.height <= 1:
            Image.new("RGBA", (256, 256), (0, 0, 0, 0)).save(os.path.join(ASSETS, name))
            print("saved", name, (256, 256))
            continue
        # Center onto a 256x256 transparent square with strict 1:1 aspect ratio.
        side = max(part.width, part.height)
        scale = 240.0 / float(max(1, side))
        nw = max(1, int(round(part.width * scale)))
        nh = max(1, int(round(part.height * scale)))
        part = part.resize((nw, nh), Image.LANCZOS)
        canvas = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        canvas.paste(part, ((256 - nw) // 2, (256 - nh) // 2), part)
        canvas.save(os.path.join(ASSETS, name))
        print("saved", name, canvas.size)


def _save_square(img: Image.Image, name: str, pad: int, min_side: int = 16, max_side: int = 512):
    """Crop by alpha, center on a square (1:1) transparent canvas and save."""
    part = crop_pad(img, pad)
    if part.width <= 1 or part.height <= 1:
        part = Image.new("RGBA", (min_side, min_side), (0, 0, 0, 0))
    side = max(part.width, part.height, min_side)
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.paste(part, ((side - part.width) // 2, (side - part.height) // 2), part)
    if side > max_side:
        canvas = canvas.resize((max_side, max_side), Image.LANCZOS)
    canvas.save(os.path.join(ASSETS, name))
    print("saved", name, canvas.size)


def process_chubrik():
    # Внешний фон удаляется строго flood-fill от 4 краёв (green_matte),
    # поэтому светлые глаза и рот внутри лица не затрагиваются.
    img = to_image(green_matte(os.path.join(RAW, "chubrik_raw.jpg")))
    arr = np.asarray(img).astype(np.float32)
    rgb = arr[:, :, :3].copy()
    a = arr[:, :, 3].copy()
    h, w = a.shape
    mask = a > 40.0
    ys, xs = np.where(mask)
    if len(xs) == 0:
        print("chubrik empty matte")
        for name in ("chubrik_body.png", "chubrik_hand_l.png", "chubrik_hand_r.png"):
            Image.new("RGBA", (64, 64), (0, 0, 0, 0)).save(os.path.join(ASSETS, name))
        return
    xmin, xmax = int(xs.min()), int(xs.max())
    ymin, ymax = int(ys.min()), int(ys.max())
    bw = xmax - xmin + 1
    bh = ymax - ymin + 1
    cx = 0.5 * float(xmin + xmax)
    cy = 0.5 * float(ymin + ymax)
    # Ширина центрального тела: максимальный непрерывный горизонтальный пробег маски,
    # содержащий центральную ось (боковые руки в него не входят).
    max_run = 0.0
    for y in range(ymin, ymax + 1):
        row_xs = np.where(mask[y])[0]
        if row_xs.size == 0:
            continue
        splits = np.where(np.diff(row_xs) > 1)[0] + 1
        for run in np.split(row_xs, splits):
            if run.size == 0:
                continue
            if float(run[0]) <= cx <= float(run[-1]):
                max_run = max(max_run, float(run[-1] - run[0] + 1))
                break
    if max_run <= 0.0:
        max_run = float(bw) * 0.62
    body_w = min(float(bw), max_run)
    # Внутренний эллипс центрального тела: всё внутри — тело, всё снаружи — руки.
    rx = max(4.0, body_w * 0.5 * 1.02)
    ry = max(4.0, float(bh) * 0.5 * 1.01)
    yy, xx = np.ogrid[:h, :w]
    inside = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2 <= 1.0

    def save_masked(part_mask: np.ndarray, name: str, pad: int, min_side: int):
        part_a = np.where(part_mask, a, 0.0)
        part_img = Image.fromarray(
            np.clip(np.dstack([rgb, part_a]), 0, 255).astype(np.uint8), "RGBA"
        )
        _save_square(part_img, name, pad, min_side)

    # Тело — только внутри эллипса: боковые руки полностью убраны, без полос и щелей.
    save_masked(inside & (a > 12.0), "chubrik_body.png", 8, 64)
    # Руки — строго вне эллипса, отдельно левая и правая.
    outside = (~inside) & (a > 20.0)
    left_mask = outside & (xx < cx)
    right_mask = outside & (xx > cx)
    save_masked(left_mask, "chubrik_hand_l.png", 4, 24)
    save_masked(right_mask, "chubrik_hand_r.png", 4, 24)


def main():
    os.makedirs(ASSETS, exist_ok=True)
    process_logo()
    process_icon()
    process_hotbar()
    process_chubrik()
    print("ASSETS DONE")


if __name__ == "__main__":
    main()
