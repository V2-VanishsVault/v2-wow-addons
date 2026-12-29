#!/usr/bin/env python3
"""Draw Lightning Bug's first bug and ring, white on clear. The AddOn no longer ships them (ADR-0129).

    python3 tools/lightning-bug-art/generate_art.py <folder>      (needs Pillow)
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

if len(sys.argv) < 2:
    sys.exit("usage: generate_art.py <folder>")
MEDIA = sys.argv[1]
SS = 8  # supersampling


def beetle(size, color=(255, 255, 255, 255), seam=(0, 0, 0, 0)):
    """A beetle seen from above, head up, drawn at size x size."""
    n = size * SS
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    u = n / 64.0  # one unit of a 64 px drawing

    def P(x, y):
        return (x * u, y * u)

    leg = max(1, round(3.2 * u))
    # Legs: three a side, each a bent line from the body out.
    for side in (-1, 1):
        for (x0, y0, x1, y1, x2, y2) in ((26, 30, 17, 25, 12, 18),
                                         (25, 38, 14, 38, 9, 42),
                                         (26, 46, 17, 51, 13, 58)):
            pts = [P(32 + side * (32 - x0), y0), P(32 + side * (32 - x1), y1), P(32 + side * (32 - x2), y2)]
            d.line(pts, fill=color, width=leg, joint="curve")
            r = leg / 2
            for (px, py) in pts:
                d.ellipse((px - r, py - r, px + r, py + r), fill=color)
    # Antennae.
    for side in (-1, 1):
        pts = [P(32 + side * 3, 14), P(32 + side * 8, 7), P(32 + side * 13, 5)]
        d.line(pts, fill=color, width=max(1, round(2.6 * u)), joint="curve")
        r = 2.4 * u
        x, y = pts[-1]
        d.ellipse((x - r, y - r, x + r, y + r), fill=color)
    # Head, then the shell.
    d.ellipse((*P(24, 10), *P(40, 24)), fill=color)
    d.ellipse((*P(17, 19), *P(47, 61)), fill=color)
    # The seam down the shell and the line under the head, cut out.
    if seam[3] == 0:
        cut = Image.new("L", (n, n), 0)
        c = ImageDraw.Draw(cut)
        c.line([P(32, 27), P(32, 57)], fill=255, width=max(1, round(2.4 * u)))
        c.arc((*P(16, 17), *P(48, 63)), 230, 310, fill=255, width=max(1, round(2.6 * u)))
        alpha = img.getchannel("A")
        alpha = Image.composite(Image.new("L", (n, n), 0), alpha, cut)
        img.putalpha(alpha)
    else:
        d.line([P(32, 27), P(32, 57)], fill=seam, width=max(1, round(2.4 * u)))
        d.arc((*P(16, 17), *P(48, 63)), 230, 310, fill=seam, width=max(1, round(2.6 * u)))
    return img.resize((size, size), Image.LANCZOS)


def ring(size=128):
    n = size * SS
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    w = n * 0.07
    d.ellipse((w, w, n - w, n - w), outline=(255, 255, 255, 255), width=round(w))
    img = img.resize((size, size), Image.LANCZOS)
    return img.filter(ImageFilter.GaussianBlur(size * 0.02))


def main():
    os.makedirs(MEDIA, exist_ok=True)
    beetle(64).save(os.path.join(MEDIA, "bug.png"))
    ring(128).save(os.path.join(MEDIA, "ring.png"))
    print("wrote bug.png, ring.png in", MEDIA)


if __name__ == "__main__":
    main()
