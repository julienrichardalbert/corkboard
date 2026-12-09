import random
from PIL import Image, ImageDraw, ImageFilter

S = 2048            # draw at 2x, downscale to 1024
k = S / 1024

def rr(d, box, r, **kw):
    d.rounded_rectangle([v * k for v in box], radius=r * k, **kw)

img = Image.new("RGBA", (S, S), (0, 0, 0, 0))

# Drop shadow under the tile
shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
rr(ImageDraw.Draw(shadow), (100, 116, 924, 940), 185, fill=(0, 0, 0, 110))
shadow = shadow.filter(ImageFilter.GaussianBlur(18 * k))
img.alpha_composite(shadow)

# Wooden frame tile (vertical gradient)
frame = Image.new("RGBA", (S, S), (0, 0, 0, 0))
fd = ImageDraw.Draw(frame)
top, bot = (176, 124, 78), (120, 78, 44)
for y in range(int(100 * k), int(924 * k)):
    t = (y - 100 * k) / (824 * k)
    c = tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3))
    fd.line([(0, y), (S, y)], fill=c + (255,))
mask = Image.new("L", (S, S), 0)
rr(ImageDraw.Draw(mask), (100, 100, 924, 924), 185, fill=255)
img.paste(frame, (0, 0), mask)

# Cork panel
cork = Image.new("RGBA", (S, S), (199, 156, 107, 255))
cd = ImageDraw.Draw(cork)
rng = random.Random(7)
for _ in range(60000):
    x, y = rng.uniform(0, S), rng.uniform(0, S)
    r = rng.uniform(1.0, 3.2) * k
    if rng.random() < 0.6:
        c = (150, 106, 62, rng.randint(30, 80))
    else:
        c = (232, 198, 150, rng.randint(30, 80))
    cd.ellipse([x, y, x + r, y + r * rng.uniform(0.6, 1.4)], fill=c)
for _ in range(1500):
    x, y = rng.uniform(0, S), rng.uniform(0, S)
    r = rng.uniform(5, 11) * k
    cd.ellipse([x, y, x + r, y + r * rng.uniform(0.5, 1.2)], fill=(150, 106, 62, rng.randint(15, 40)))
cork_mask = Image.new("L", (S, S), 0)
rr(ImageDraw.Draw(cork_mask), (152, 152, 872, 872), 138, fill=255)
# inner shadow where cork meets frame
inner = Image.new("RGBA", (S, S), (0, 0, 0, 0))
rr(ImageDraw.Draw(inner), (152, 152, 872, 872), 138, outline=(60, 35, 15, 150), width=int(14 * k))
inner = inner.filter(ImageFilter.GaussianBlur(8 * k))
img.paste(cork, (0, 0), cork_mask)
inner_masked = Image.new("RGBA", (S, S), (0, 0, 0, 0))
inner_masked.paste(inner, (0, 0), cork_mask)
img.alpha_composite(inner_masked)

# Three columns of straight paper cards
paper = (255, 252, 244, 255)
line = (190, 180, 165, 255)
cols = [(206, 2), (412, 1), (618, 2)]   # (x, number of cards)
col_w = 200
badge_colors = {(0, 0): (61, 122, 219), (2, 1): (217, 69, 64)}
for ci, (x, n) in enumerate(cols):
    y = 262
    for j in range(n):
        h = 210 if (ci + j) % 2 == 0 else 170
        cs = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        rr(ImageDraw.Draw(cs), (x, y + 8, x + col_w, y + h + 8), 14, fill=(40, 20, 5, 120))
        cs = cs.filter(ImageFilter.GaussianBlur(9 * k))
        img.alpha_composite(cs)
        d = ImageDraw.Draw(img)
        rr(d, (x, y, x + col_w, y + h), 14, fill=paper)
        # text lines
        ly = y + 42
        widths = [0.72, 0.55, 0.64]
        for w in widths[: 2 if h < 200 else 3]:
            rr(d, (x + 26, ly, x + 26 + (col_w - 52) * w, ly + 16), 8, fill=line)
            ly += 40
        if (ci, j) in badge_colors:
            bx, by = x + col_w - 46, y + 22
            d.ellipse([v * k for v in (bx, by, bx + 28, by + 28)], fill=badge_colors[(ci, j)] + (255,))
        y += h + 26

out = img.resize((1024, 1024), Image.LANCZOS)
out.save("icon_1024.png")
# .icns with all the standard sizes
out.save("AppIcon.icns", sizes=[(16, 16), (32, 32), (64, 64), (128, 128), (256, 256), (512, 512), (1024, 1024)])
out.resize((64, 64), Image.LANCZOS).save("icon_64.png")
print("ok")
