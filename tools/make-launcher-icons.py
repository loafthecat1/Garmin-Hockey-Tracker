#!/usr/bin/env python3
"""Draw the launcher icon at every size the supported watches ask for.

Garmin devices want launcher icons in twenty different sizes, from 26x26 to
70x70. Shipping one bitmap means the compiler rescales it for almost every
watch, which is both a warning per device and a visibly soft icon on half of
them. So render it once per size instead, and generate the jungle lines that
point each device at the right one.

    python3 tools/make-launcher-icons.py

Rewrites IndoorHockey/resources-icon-<W>x<H>/ and IndoorHockey/icons.jungle.
Re-run it after adding devices to the manifest.

    python3 tools/make-launcher-icons.py --redraw

Repaints the icon in the folders that already exist, without reading device
files or touching icons.jungle - for changing the drawing on a machine that
does not have every device's SDK files installed.
"""

import json
import os
import re
import shutil
import sys

try:
    from PIL import Image, ImageDraw, ImageFilter
except ImportError:
    sys.exit("needs Pillow: pip install --user Pillow")

HERE = os.path.dirname(os.path.abspath(__file__))
APP = os.path.join(os.path.dirname(HERE), "IndoorHockey")
DEVICES = os.path.expanduser("~/.Garmin/ConnectIQ/Devices")

SUPERSAMPLE = 8


PINK = (255, 43, 214)
CYAN = (34, 211, 238)
GOLD = (255, 214, 70)
GRID = (190, 30, 160)


def _lerp(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def draw(width, height):
    """Neon Grid: a synthwave sun on a grid floor, inside the shift ring.

    Matches the app's Neon Grid screens. The ring is the one the watch draws
    around the edge during a shift, cyan fading to magenta as the in-game ring
    does; inside it, the ready screen's horizon grid with a sun setting on it.

    The scene sits on a black disc, so it reads the same on the dark app list
    and on a light background. Below 40px the grid and the sun's stripes would
    turn to mush, so the small sizes keep only the sun, the horizon and one
    floor line.
    """
    size = min(width, height)
    n = size * SUPERSAMPLE
    small = size < 40
    c = n // 2

    ring = max(SUPERSAMPLE, int(n * (0.12 if small else 0.10)))
    pad = int(n * 0.07) + ring // 2
    inner = pad + ring // 2 - SUPERSAMPLE // 2

    # The scene: black sky, the sun, the floor grid.
    scene = Image.new("RGBA", (n, n), (0, 0, 0, 255))
    sd = ImageDraw.Draw(scene)
    horizon = int(n * 0.62)
    r = int(n * (0.24 if small else 0.22))
    sun_cy = horizon - int(r * 0.25)
    band = max(SUPERSAMPLE, n // 34)
    stripe_top = sun_cy - r * 0.1
    for y in range(sun_cy - r, horizon):
        if not small and y > stripe_top:
            # Stripes that widen towards the horizon, synthwave-sun style.
            k = (y - stripe_top) / (horizon - stripe_top)
            if (y - int(stripe_top)) % (band * 3) < int(band * (0.5 + 1.2 * k)):
                continue
        dx = int(max(0, r * r - (y - sun_cy) ** 2) ** 0.5)
        t = (y - (sun_cy - r)) / (horizon - (sun_cy - r))
        sd.line([(c - dx, y), (c + dx, y)], fill=_lerp(GOLD, PINK, t * 1.1) + (255,))

    lw = max(SUPERSAMPLE // 2, int(n * 0.016))
    if small:
        y = horizon + n * 0.13
        sd.line([(0, y), (n, y)], fill=GRID + (255,), width=lw * 2)
    else:
        # Floor lines at even depths, rays aimed at a vanishing point above
        # the horizon - the same projection the ready screen draws.
        vy = horizon - n * 0.12
        cc = (horizon - vy) * 4.0
        for depth in (2.6, 1.7, 1.25):
            y = vy + cc / depth
            sd.line([(0, y), (n, y)], fill=GRID + (255,), width=lw)
        step = n / 4.5
        t = (horizon - vy) / (n - vy)
        for k in range(-4, 5):
            sd.line([(c + k * step * t, horizon), (c + k * step, n)],
                    fill=GRID + (255,), width=lw)
    sd.line([(0, horizon), (n, horizon)], fill=PINK + (255,), width=lw * 2)

    disc = Image.new("L", (n, n), 0)
    ImageDraw.Draw(disc).ellipse([inner, inner, n - inner, n - inner], fill=255)
    body = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    body.paste(scene, (0, 0), disc)

    # The ring: cyan at the top to magenta at the bottom, with a soft glow.
    band_mask = Image.new("L", (n, n), 0)
    bm = ImageDraw.Draw(band_mask)
    o, i = pad - ring // 2, pad + ring // 2
    bm.ellipse([o, o, n - o, n - o], fill=255)
    bm.ellipse([i, i, n - i, n - i], fill=0)
    gradient = Image.new("RGBA", (n, n))
    gd = ImageDraw.Draw(gradient)
    for y in range(n):
        gd.line([(0, y), (n, y)], fill=_lerp(CYAN, PINK, y / (n - 1)) + (255,))
    ring_layer = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    ring_layer.paste(gradient, (0, 0), band_mask)
    glow = ring_layer.filter(ImageFilter.GaussianBlur(n * 0.03))
    glow.putalpha(glow.split()[3].point(lambda v: int(v * 0.7)))

    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    img.alpha_composite(glow)
    img.alpha_composite(body)
    img.alpha_composite(ring_layer)
    img = img.resize((size, size), Image.LANCZOS)
    if (width, height) != (size, size):
        # Non-square icon slots (40x33): centre the square icon in them.
        framed = Image.new("RGBA", (width, height), (0, 0, 0, 0))
        framed.paste(img, ((width - size) // 2, (height - size) // 2))
        img = framed
    return img


def icon_size(device):
    path = os.path.join(DEVICES, device, "compiler.json")
    if not os.path.exists(path):
        return None
    with open(path) as fh:
        spec = json.load(fh).get("launcherIcon") or {}
    w, h = spec.get("width"), spec.get("height")
    return (w, h) if w and h else None


def redraw():
    count = 0
    for folder in sorted(os.listdir(APP)):
        m = re.match(r"resources-icon-(\d+)x(\d+)$", folder)
        if not m:
            continue
        w, h = int(m.group(1)), int(m.group(2))
        draw(w, h).save(os.path.join(APP, folder, "drawables", "launcher_icon.png"))
        count += 1
    draw(60, 60).save(os.path.join(APP, "resources", "drawables", "launcher_icon.png"))
    print("redrew %d sizes and the fallback" % count)


def main():
    if "--redraw" in sys.argv[1:]:
        redraw()
        return
    manifest = open(os.path.join(APP, "manifest.xml")).read()
    products = re.findall(r'<iq:product id="([^"]+)"', manifest)
    if not products:
        sys.exit("no products in manifest.xml")

    wanted = {}
    missing = []
    for device in products:
        size = icon_size(device)
        if size is None:
            missing.append(device)
        else:
            wanted.setdefault(size, []).append(device)

    for stale in os.listdir(APP):
        if stale.startswith("resources-icon-"):
            shutil.rmtree(os.path.join(APP, stale))

    lines = ["# Generated by tools/make-launcher-icons.py - do not edit by hand.",
             "# Points each device at a launcher icon drawn at its own size.", ""]
    for (w, h), devices in sorted(wanted.items()):
        folder = "resources-icon-%dx%d" % (w, h)
        target = os.path.join(APP, folder, "drawables")
        os.makedirs(target)
        draw(w, h).save(os.path.join(target, "launcher_icon.png"))
        with open(os.path.join(target, "drawables.xml"), "w") as fh:
            fh.write('<drawables>\n'
                     '    <bitmap id="LauncherIcon" filename="launcher_icon.png" />\n'
                     '</drawables>\n')
        for device in sorted(devices):
            lines.append("%s.resourcePath = $(%s.resourcePath);%s" % (device, device, folder))
        lines.append("")

    with open(os.path.join(APP, "icons.jungle"), "w") as fh:
        fh.write("\n".join(lines))

    # The fallback the manifest points at, used by any device without a folder
    # of its own above. It was drawn by hand once and then never updated, so it
    # went on shipping the previous mark after this script changed; writing it
    # here means the two cannot drift apart again.
    base = os.path.join(APP, "resources", "drawables", "launcher_icon.png")
    draw(60, 60).save(base)

    print("%d sizes for %d devices" % (len(wanted), len(products) - len(missing)))
    if missing:
        print("no device files installed for: %s" % ", ".join(missing))


if __name__ == "__main__":
    main()
