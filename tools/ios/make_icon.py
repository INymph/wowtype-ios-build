"""Render the 1024 px WowType iOS icon (no external assets or fonts required)."""

from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter


def lerp(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def main():
    size = 1024
    scale = 2
    s = size * scale
    # Diagonal midnight-blue to mint gradient.
    top = (12, 40, 68)
    bottom = (37, 180, 164)
    gradient = Image.new("RGB", (s, s))
    px = gradient.load()
    for y in range(s):
        for x in range(s):
            t = min(1.0, max(0.0, (x * 0.42 + y * 0.58) / (s - 0.99)))
            # Ease the ramp so the top stays deep and the lower-right glows.
            t = t * t * (3 - 2 * t)
            px[x, y] = lerp(top, bottom, t)
    img = gradient.convert("RGBA")

    # Soft halo behind the keyboard slab.
    halo = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    hd = ImageDraw.Draw(halo)
    hd.rounded_rectangle((170 * scale, 270 * scale, 854 * scale, 790 * scale),
                         radius=112 * scale, fill=(86, 239, 214, 72))
    halo = halo.filter(ImageFilter.GaussianBlur(42 * scale))
    img = Image.alpha_composite(img, halo)
    d = ImageDraw.Draw(img)

    # Main slab.
    slab = (182, 248, 842, 758)
    d.rounded_rectangle(tuple(v * scale for v in slab), radius=104 * scale,
                        fill=(10, 26, 45, 238), outline=(180, 255, 241, 40),
                        width=3 * scale)

    # Three rows of sculpted keys.
    key_color = (226, 248, 244, 235)
    row_specs = [
        (6, 318, 542, 76),
        (6, 412, 542, 76),
        (7, 514, 542, 78),
    ]
    for count, top_y, total_w, h in row_specs:
        gap = 18
        kw = (total_w - gap * (count - 1)) / count
        left = (size - total_w) / 2
        for i in range(count):
            x0 = left + i * (kw + gap)
            d.rounded_rectangle((x0 * scale, top_y * scale, (x0 + kw) * scale, (top_y + h) * scale),
                                radius=18 * scale, fill=key_color)
            # A small inset makes the keys feel like recessed glass.
            if count == 6:
                d.rounded_rectangle(((x0 + 14) * scale, (top_y + 18) * scale,
                                     (x0 + kw - 14) * scale, (top_y + h - 18) * scale),
                                    radius=9 * scale, fill=(14, 43, 67, 245))

    # Bottom row: wide spacebar and accent keys.
    # left function key
    d.rounded_rectangle((221 * scale, 618 * scale, 327 * scale, 696 * scale),
                        radius=19 * scale, fill=(52, 110, 133, 255))
    # mint space bar
    d.rounded_rectangle((348 * scale, 618 * scale, 662 * scale, 696 * scale),
                        radius=19 * scale, fill=(82, 232, 202, 255))
    # three little dots on the spacebar
    for cx in (483, 505, 527):
        d.ellipse(((cx - 5) * scale, 652 * scale, (cx + 5) * scale, 662 * scale),
                  fill=(8, 48, 58, 230))
    # right return key
    d.rounded_rectangle((683 * scale, 618 * scale, 801 * scale, 696 * scale),
                        radius=19 * scale, fill=(80, 158, 250, 255))
    # return arrow drawn from primitives
    d.line([(764 * scale, 645 * scale), (764 * scale, 672 * scale), (710 * scale, 672 * scale)],
           fill=(8, 37, 62, 255), width=12 * scale)
    d.line([(727 * scale, 654 * scale), (709 * scale, 672 * scale), (727 * scale, 690 * scale)],
           fill=(8, 37, 62, 255), width=12 * scale, joint="curve")

    # A small glowing diamond at the upper-right adds a memorable silhouette.
    d.rounded_rectangle((748 * scale, 206 * scale, 818 * scale, 232 * scale),
                        radius=13 * scale, fill=(225, 255, 245, 235))
    d.rounded_rectangle((769 * scale, 185 * scale, 797 * scale, 253 * scale),
                        radius=13 * scale, fill=(225, 255, 245, 235))

    out = img.convert("RGB").resize((size, size), Image.Resampling.LANCZOS)
    target = Path(__file__).resolve().parents[2] / "ios/Resources/App/Assets.xcassets/AppIcon.appiconset/icon-1024.png"
    target.parent.mkdir(parents=True, exist_ok=True)
    out.save(target, format="PNG", optimize=True)
    print(f"Wrote {target} ({target.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
