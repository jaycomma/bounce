# Draws the Bounce icon: a cricket about to jump. Needs Pillow. Run in this folder.
from PIL import Image, ImageDraw, ImageFilter
import os
S = 2048; k = S / 1024

def lerp(a, b, t): return tuple(round(x + (y - x) * t) for x, y in zip(a, b))
def bez(p, n=80):
    out = []
    for i in range(n + 1):
        t = i / n; q = list(p)
        while len(q) > 1: q = [((1 - t) * a[0] + t * b[0], (1 - t) * a[1] + t * b[1]) for a, b in zip(q, q[1:])]
        out.append(q[0])
    return out
def stroke(d, pts, w0, w1, c):  # tapered line with round ends
    dense = []
    for a, b in zip(pts, pts[1:]):
        m = max(2, int(((a[0]-b[0])**2 + (a[1]-b[1])**2) ** .5 / 2))
        dense += [(a[0]+(b[0]-a[0])*i/m, a[1]+(b[1]-a[1])*i/m) for i in range(m)]
    dense.append(pts[-1])
    for i, (x, y) in enumerate(dense):
        r = (w0 + (w1 - w0) * i / len(dense)) / 2
        d.ellipse([(x-r)*k, (y-r)*k, (x+r)*k, (y+r)*k], fill=c)
def poly(d, pts, c): d.polygon([(x*k, y*k) for x, y in pts], fill=c)

# background: emerald, lit from the upper right
g = Image.new('RGB', (128, 128)); px = g.load()
for y in range(128):
    for x in range(128):
        t = min(1, (((x - 100) ** 2 + (y - 20) ** 2) ** .5) / 150)
        px[x, y] = lerp((52, 226, 138), (4, 78, 66), t ** .85)
bg = g.resize((S, S), Image.BICUBIC)

m = Image.new('L', (S, S), 0); d = ImageDraw.Draw(m)
# feelers
stroke(d, bez([(752, 452), (850, 300), (760, 178), (560, 196)]), 17, 7, 255)
stroke(d, bez([(778, 462), (905, 352), (905, 238), (806, 150)]), 17, 7, 255)
# front and middle legs
stroke(d, [(668, 590), (742, 664), (712, 790)], 30, 17, 255); stroke(d, [(712, 790), (752, 796)], 17, 12, 255)
stroke(d, [(566, 610), (600, 694), (548, 790)], 30, 17, 255); stroke(d, [(548, 790), (588, 796)], 17, 12, 255)
# body and head
body = bez([(196, 668), (330, 520), (520, 428), (706, 420)]) + bez([(706, 420), (830, 418), (850, 520), (790, 566)]) + bez([(790, 566), (690, 640), (430, 700), (196, 668)])
poly(d, body, 255)
stroke(d, [(204, 664), (150, 690)], 14, 7, 255)
# wing line and neck, cut out of the body
cut = Image.new('L', (S, S), 0); c = ImageDraw.Draw(cut)
stroke(c, bez([(686, 420), (640, 490), (650, 560), (700, 622)]), 12, 12, 255)
stroke(c, bez([(650, 500), (520, 520), (380, 580), (262, 662)]), 12, 8, 255)
c.ellipse([752*k, 466*k, 790*k, 504*k], fill=255)
m.paste(0, (0, 0), cut)
# the big jumping leg, with a gap around it so it reads at small sizes
def leg(d, grow, v):
    thigh = bez([(560+grow, 640+grow), (500, 470-grow*2), (390, 330-grow*2), (296-grow, 286-grow)]) + bez([(296-grow, 286-grow), (300-grow*2, 420+grow), (390-grow, 610+grow), (560+grow, 640+grow)])
    poly(d, thigh, v)
    if grow: stroke(d, thigh + thigh[:1], grow*1.2, grow*1.2, v)
    stroke(d, [(300, 296), (214, 556), (232, 786)], 36+grow*1.6, 20+grow*1.6, v); stroke(d, [(232, 786), (164, 798)], 20+grow*1.6, 13+grow*1.6, v)
leg(d, 14, 0); leg(d, 0, 255)

shadow = m.filter(ImageFilter.GaussianBlur(22 * k))
bg.paste((2, 48, 42), (0, round(16 * k)), shadow.point(lambda v: v * 45 // 100))
ink = Image.new('RGB', (1, 256)); q = ink.load()
for y in range(256): q[0, y] = lerp((255, 255, 255), (198, 255, 224), y / 255)
bg.paste(ink.resize((S, S)), (0, 0), m)

os.makedirs('icons', exist_ok=True)
bg.resize((1024, 1024), Image.LANCZOS).save('icons/preview.png')
for n in (20, 29, 40, 60):
    for s in (2, 3): bg.resize((n*s, n*s), Image.LANCZOS).save(f'icons/AppIcon{n}x{n}@{s}x.png')
# white cricket on nothing, for use inside the app
box = [90*k, 90*k, 934*k, 934*k]; glyph = m.crop([round(v) for v in box])
for s in (2, 3):
    z = 120 * s; a = glyph.resize((z, z), Image.LANCZOS); im = Image.new('RGBA', (z, z), (255, 255, 255, 0)); im.putalpha(a); im.save(f'icons/cricket@{s}x.png')
sheet = Image.new('RGB', (760, 420), (240, 240, 245)); x = 20
for z in (380, 120, 80, 58, 40):
    im = bg.resize((z, z), Image.LANCZOS); mask = Image.new('L', (z*4, z*4), 0); ImageDraw.Draw(mask).rounded_rectangle([0, 0, z*4-1, z*4-1], z*.9, fill=255)
    sheet.paste(im, (x, 20), mask.resize((z, z), Image.LANCZOS)); x += z + 10
import sys
if len(sys.argv) > 1: sheet.save(sys.argv[1])
