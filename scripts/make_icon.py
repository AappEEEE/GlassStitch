"""Generate GlassStitch's 1024px opaque App Store-style icon with Pillow."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[1] / "GlassStitch" / "Resources" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
S = 2
N = 1024 * S


def px(v):
    return int(round(v * S))


def box(values):
    return tuple(px(v) for v in values)


def rounded_mask(bounds, radius):
    mask = Image.new("L", (N, N), 0)
    ImageDraw.Draw(mask).rounded_rectangle(box(bounds), radius=px(radius), fill=255)
    return mask


def gradient_rgba(bounds, top, bottom, radius):
    x0, y0, x1, y1 = box(bounds)
    w, h = x1 - x0, y1 - y0
    t = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None, None]
    t = np.repeat(t, w, axis=1)
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    for channel in range(4):
        arr[:, :, channel] = np.clip(top[channel] * (1 - t[:, :, 0]) + bottom[channel] * t[:, :, 0], 0, 255).astype(np.uint8)
    layer = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    layer.paste(Image.fromarray(arr, "RGBA"), (x0, y0), rounded_mask(bounds, radius).crop((x0, y0, x1, y1)))
    return layer


def glass_panel(canvas, bounds, radius, top, bottom, border_alpha, border_width=3.0):
    canvas.alpha_composite(gradient_rgba(bounds, top, bottom, radius))
    overlay = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)
    draw.rounded_rectangle(box(bounds), radius=px(radius), outline=(255, 255, 255, border_alpha), width=px(border_width))
    inset = border_width + 3
    inner = (bounds[0] + inset, bounds[1] + inset, bounds[2] - inset, bounds[3] - inset)
    draw.rounded_rectangle(box(inner), radius=px(max(1, radius - inset)), outline=(255, 255, 255, max(12, border_alpha // 4)), width=px(1.4))
    canvas.alpha_composite(overlay)


def soft_shadow(canvas, bounds, radius, offset, blur, alpha):
    layer = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(layer).rounded_rectangle(box(bounds), radius=px(radius), fill=(6, 10, 40, alpha))
    layer = layer.filter(ImageFilter.GaussianBlur(px(blur)))
    shifted = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    shifted.alpha_composite(layer, (px(offset[0]), px(offset[1])))
    canvas.alpha_composite(shifted)


# Vivid blue → indigo → violet background with soft colored light.
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
u = xx / (N - 1)
v = yy / (N - 1)
top = np.array([20, 108, 255], dtype=np.float32)
mid = np.array([62, 76, 255], dtype=np.float32)
bottom = np.array([151, 55, 245], dtype=np.float32)
t = np.clip((u * 0.42 + v * 0.58), 0, 1)
rgb = np.zeros((N, N, 3), dtype=np.float32)
for c in range(3):
    lower = top[c] * (1 - np.clip(t / 0.5, 0, 1)) + mid[c] * np.clip(t / 0.5, 0, 1)
    upper = mid[c] * (1 - np.clip((t - 0.5) / 0.5, 0, 1)) + bottom[c] * np.clip((t - 0.5) / 0.5, 0, 1)
    rgb[:, :, c] = np.where(t <= 0.5, lower, upper)


def glow(cx, cy, radius, color, strength):
    global rgb
    d2 = ((xx - cx * N) ** 2 + (yy - cy * N) ** 2) / ((radius * N) ** 2)
    falloff = np.exp(-d2 * 2.6) * strength
    for c in range(3):
        rgb[:, :, c] += (color[c] - rgb[:, :, c]) * falloff


glow(0.12, 0.12, 0.55, (80, 228, 255), 0.62)
glow(0.88, 0.84, 0.58, (255, 98, 226), 0.44)
glow(0.22, 0.82, 0.48, (68, 160, 255), 0.26)
glow(0.5, 0.04, 0.4, (160, 225, 255), 0.16)
# Gentle vignette for depth.
vig = ((u - 0.5) ** 2 + (v - 0.5) ** 2)
rgb *= (1.0 - 0.13 * np.clip(vig * 2.2, 0, 1))[:, :, None]
base = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB").convert("RGBA")

# Frosted light orbs behind the main glass sheet.
for cx, cy, r, a0, a1 in [(216, 232, 146, 58, 20), (824, 798, 172, 42, 14), (818, 192, 54, 64, 24)]:
    orb = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    arr = np.zeros((px(2 * r), px(2 * r), 4), dtype=np.uint8)
    oy, ox = np.mgrid[0:px(2 * r), 0:px(2 * r)].astype(np.float32)
    radial = np.clip(1.0 - ((ox - px(r)) ** 2 + (oy - px(r)) ** 2) / (px(r) ** 2), 0, 1) ** 0.55
    arr[:, :, 0:3] = 255
    arr[:, :, 3] = np.clip(a1 + (a0 - a1) * radial, 0, 255).astype(np.uint8)
    disc = Image.new("L", (px(2 * r), px(2 * r)), 0)
    ImageDraw.Draw(disc).ellipse((0, 0, px(2 * r) - 1, px(2 * r) - 1), fill=255)
    orb.paste(Image.fromarray(arr, "RGBA"), (px(cx - r), px(cy - r)), disc)
    rim = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(rim).ellipse(box((cx - r, cy - r, cx + r, cy + r)), outline=(255, 255, 255, 92), width=px(2.4))
    orb.alpha_composite(rim)
    base.alpha_composite(orb)

# A tall frosted-glass screenshot sheet.
panel = (282, 130, 742, 894)
soft_shadow(base, panel, 92, (0, 28), 38, 105)
soft_shadow(base, (282, 130, 742, 894), 92, (0, 6), 10, 60)
glass_panel(base, panel, 92, (255, 255, 255, 92), (255, 255, 255, 26), 168, 3.4)

# Subtle glass highlight sweeping across the upper-left corner.
highlight = Image.new("RGBA", (N, N), (0, 0, 0, 0))
ImageDraw.Draw(highlight).rounded_rectangle(box((298, 148, 726, 520)), radius=px(76), fill=(255, 255, 255, 22))
highlight = highlight.filter(ImageFilter.GaussianBlur(px(24)))
highlight.putalpha(Image.composite(highlight.getchannel("A"), Image.new("L", (N, N), 0), rounded_mask(panel, 92)))
base.alpha_composite(highlight)

# Inner feed cards: a compact visual story made from translucent UI blocks.
tiles = [(328, 186, 696, 350), (328, 378, 696, 534), (328, 562, 696, 730), (328, 758, 696, 862)]
for i, tile in enumerate(tiles):
    glass_panel(base, tile, 40, (255, 255, 255, 58), (255, 255, 255, 26), 75, 2.2)

content = Image.new("RGBA", (N, N), (0, 0, 0, 0))
d = ImageDraw.Draw(content)
# Tile 1 — avatar + headline.
for j, (r, g, b) in enumerate([(120, 236, 255), (155, 180, 255)]):
    pass
d.ellipse(box((356, 224, 434, 302)), fill=(190, 238, 255, 200))
d.ellipse(box((366, 276, 424, 334)), fill=(255, 255, 255, 210))
d.ellipse(box((381, 232, 409, 260)), fill=(255, 255, 255, 230))
for rect, alpha in [((458, 228, 654, 246), 220), ((458, 266, 610, 282), 160), ((458, 298, 560, 310), 110)]:
    d.rounded_rectangle(box(rect), radius=px(9), fill=(255, 255, 255, alpha))
# Tile 2 — bar chart / activity.
heights = [34, 58, 44, 84, 68, 104, 82]
for idx, h in enumerate(heights):
    x = 364 + idx * 44
    alpha = 125 + idx * 15
    d.rounded_rectangle(box((x, 500 - h, x + 26, 500)), radius=px(13), fill=(255, 255, 255, min(235, alpha)))
# Tile 3 — image strip + copy.
d.rounded_rectangle(box((356, 594, 476, 698)), radius=px(26), fill=(114, 233, 255, 190))
d.ellipse(box((384, 616, 412, 644)), fill=(255, 255, 255, 225))
d.polygon([(px(368), px(684)), (px(408), px(640)), (px(440), px(670)), (px(468), px(650)), (px(468), px(690)), (px(368), px(690))], fill=(255, 255, 255, 210))
for rect, alpha in [((498, 600, 666, 618), 220), ((498, 636, 632, 652), 160), ((498, 670, 590, 682), 110)]:
    d.rounded_rectangle(box(rect), radius=px(9), fill=(255, 255, 255, alpha))
# Tile 4 — pill tags at the bottom edge.
for rect, alpha in [((360, 790, 468, 824), 195), ((488, 790, 596, 824), 215), ((616, 790, 668, 824), 140)]:
    d.rounded_rectangle(box(rect), radius=px(17), fill=(255, 255, 255, alpha))
# Clip the content to the glass sheet so nothing spills outside.
content.putalpha(Image.composite(content.getchannel("A"), Image.new("L", (N, N), 0), rounded_mask(panel, 84)))
base.alpha_composite(content)

# Outer rim highlight drawn last so it sits above the content.
rim = Image.new("RGBA", (N, N), (0, 0, 0, 0))
rd = ImageDraw.Draw(rim)
rd.rounded_rectangle(box((284, 132, 740, 892)), radius=px(90), outline=(255, 255, 255, 205), width=px(3))
rd.arc(box((310, 152, 714, 540)), 196, 302, fill=(255, 255, 255, 180), width=px(5))
base.alpha_composite(rim)

# The luminous "stitch": a dashed white thread with two ring nodes over the overlap seams.
thread = Image.new("RGBA", (N, N), (0, 0, 0, 0))
td = ImageDraw.Draw(thread)
thread_x = 668
dash, gap, thick = 54, 30, 11
y = 158
while y < 866:
    y_end = min(y + dash, 866)
    td.rounded_rectangle(box((thread_x - thick / 2, y, thread_x + thick / 2, y_end)), radius=px(thick / 2), fill=(255, 255, 255, 238))
    y += dash + gap
for node_y in (372, 552, 742):
    r = 22
    td.ellipse(box((thread_x - r, node_y - r, thread_x + r, node_y + r)), fill=(34, 150, 255, 235), outline=(255, 255, 255, 250), width=px(7))
    td.ellipse(box((thread_x - 5, node_y - 5, thread_x + 5, node_y + 5)), fill=(255, 255, 255, 255))
glow_layer = thread.filter(ImageFilter.GaussianBlur(px(11)))
# Boost the glow in cyan-white.
glow_arr = np.asarray(glow_layer).astype(np.float32)
glow_arr[:, :, 0] = 140
glow_arr[:, :, 1] = 220
glow_arr[:, :, 2] = 255
glow_arr[:, :, 3] = np.clip(glow_arr[:, :, 3] * 1.7, 0, 200)
base.alpha_composite(Image.fromarray(glow_arr.astype(np.uint8), "RGBA"))
base.alpha_composite(thread)

# Tiny four-point sparkles outside the sheet for a polished, non-generic finish.
spark = Image.new("RGBA", (N, N), (0, 0, 0, 0))
sd = ImageDraw.Draw(spark)


def star(cx, cy, arm, alpha):
    sd.polygon([(px(cx), px(cy - arm)), (px(cx + arm * 0.24), px(cy - arm * 0.24)), (px(cx + arm), px(cy)),
                (px(cx + arm * 0.24), px(cy + arm * 0.24)), (px(cx), px(cy + arm)),
                (px(cx - arm * 0.24), px(cy + arm * 0.24)), (px(cx - arm), px(cy)),
                (px(cx - arm * 0.24), px(cy - arm * 0.24))], fill=(255, 255, 255, alpha))


star(186, 404, 30, 225)
star(848, 346, 20, 200)
star(790, 134, 15, 170)
base.alpha_composite(spark.filter(ImageFilter.GaussianBlur(px(1.1))))
base.alpha_composite(spark)

final = base.convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
OUT.parent.mkdir(parents=True, exist_ok=True)
final.save(OUT, format="PNG", optimize=True)
print(f"Wrote {OUT} ({OUT.stat().st_size} bytes)")
