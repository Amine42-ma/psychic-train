# يصنع أرضية وجمهور كل ملعب (ما عدا STADIUM). شغّله من مجلد اللعبة.
import numpy as np, random
from PIL import Image, ImageDraw
W, H = 800, 1100
rs = np.random.default_rng(7); random.seed(7)
em0 = np.array(Image.open("floor_emission.png").convert("RGB").resize((W, H)), float)
al0 = np.array(Image.open("floor_albedo.png").convert("RGB").resize((W, H)), float)
a = np.clip(em0.max(2, keepdims=True) / 110, 0, 1)  # قناع خطوط الملعب
Y, X = np.mgrid[0:H, 0:W].astype(float)

def noise(c):
    small = (rs.random((H // c + 2, W // c + 2)) * 255).astype(np.uint8)
    return np.array(Image.fromarray(small).resize((W, H), Image.BICUBIC), float) / 255 - .5

def base(col, amp):
    return np.array(col, float) + (noise(90) * amp + noise(14) * amp * .4)[..., None]

def floor(i, img, glow=None):
    e = em0.copy() if glow is None else np.maximum(em0, glow)
    for name, v in (("floor", img * (1 - a) + al0 * a), ("floor_em", e * 1.0)):
        Image.fromarray(np.clip(v, 0, 255).astype(np.uint8)).save(f"map{i}_{name}.png", optimize=True)

# صحراء: رمال متموجة
floor(1, base((172, 126, 70), 40) + (np.sin((Y + X * .25 + noise(120) * 160) / 9) * 9)[..., None])
# جليد: تشققات
ice = Image.fromarray(np.clip(base((86, 142, 186), 45), 0, 255).astype(np.uint8)); d = ImageDraw.Draw(ice)
for _ in range(70):
    p = [(random.uniform(0, W), random.uniform(0, H))]
    for _ in range(6):
        p.append((p[-1][0] + random.uniform(-40, 40), p[-1][1] + random.uniform(-40, 40)))
    d.line(p, fill=(190, 225, 245), width=1)
floor(2, np.array(ice, float))
# بركان: صخر أسود بشقوق حمم
wx, wy = X + noise(40) * 40, Y + noise(40) * 40
d1 = np.full((H, W), 1e9); d2 = d1.copy()
for px, py in rs.random((70, 2)) * (W, H):
    q = np.hypot(wx - px, wy - py)
    d2 = np.minimum(d2, np.maximum(d1, q)); d1 = np.minimum(d1, q)
lava = np.clip(1 - (d2 - d1) / 7, 0, 1)[..., None]
floor(3, base((40, 24, 22), 30) * (1 - lava) + np.array((255, 100, 10)) * lava, lava * (190, 60, 0))
# مدينة النيون: شبكة مضيئة
g = np.zeros((H, W, 3))
g[(X % 50 < 2) | (Y % 50 < 2)] = (120, 20, 140)
g[(X % 200 < 3) | (Y % 200 < 3)] = (0, 170, 200)
floor(4, base((16, 9, 36), 10) + g * .7, g * .45)
# الفضاء: سطح كوكب بفوهات
moon = base((84, 74, 112), 45)
for _ in range(55):
    cx, cy, r = random.uniform(0, W), random.uniform(0, H), random.uniform(8, 55)
    q = np.hypot(X - cx, Y - cy) / r
    moon -= ((q < 1) * 24)[..., None]
    moon += ((np.abs(q - 1) < .12) * np.where(Y < cy, 34, 10))[..., None]
floor(5, moon)

# ---------- الجمهور ----------
TEAM = {"crowd": [(200, 40, 40), (40, 110, 230), (230, 115, 20), (50, 160, 80), (220, 220, 225)],
        "crowd_blue": [(35, 105, 225), (80, 160, 235), (220, 220, 230)],
        "crowd_orange": [(232, 118, 22), (240, 170, 60), (225, 220, 215)]}

def fig(d, kind, x, y, t, s_=1):
    def E(a_, b, c, e, f): d.ellipse([x + a_ * s_, y + b * s_, x + c * s_, y + e * s_], fill=f)
    def R(a_, b, c, e, f): d.rounded_rectangle([x + a_ * s_, y + b * s_, x + c * s_, y + e * s_], 12 * s_, fill=f)
    def P(f, *p): d.polygon([(x + i * s_, y + j * s_) for i, j in p], fill=f)
    if kind == 1:  # جِمال
        c = random.choice([(196, 148, 92), (170, 120, 70), (214, 172, 118)])
        E(2, 66, 86, 140, c); E(20, 46, 60, 90, c)
        P(c, (56, 90), (68, 24), (84, 28), (80, 96)); E(62, 8, 102, 40, c)
        P(c, (68, 14), (70, 0), (78, 12)); E(82, 16, 90, 24, (20, 15, 10)); R(14, 84, 56, 118, t)
    elif kind == 2:  # بطاريق
        E(8, 8, 88, 150, (24, 28, 40)); E(22, 42, 74, 150, (235, 240, 245))
        for i in (30, 54):
            E(i, 22, i + 14, 38, (255, 255, 255)); E(i + 4, 26, i + 10, 34, (0, 0, 0))
        P((245, 150, 30), (38, 40), (58, 40), (48, 56)); R(14, 60, 82, 76, t)
    elif kind == 3:  # وحوش البركان
        c = random.choice([(170, 30, 25), (110, 25, 20), (200, 70, 20)])
        R(8, 66, 88, 150, t); E(14, 14, 82, 80, c)
        for s in (1, -1):
            P((235, 215, 180), (48 - 30 * s, 34), (48 - 40 * s, 0), (48 - 12 * s, 20))
            P((255, 230, 40), (48 - 24 * s, 38), (48 - 6 * s, 48), (48 - 22 * s, 52))
        P((255, 255, 255), (34, 62), (40, 72), (46, 62), (52, 72), (58, 62))
    elif kind == 4:  # روبوتات
        d.line([x + 48 * s_, y + 2 * s_, x + 48 * s_, y + 20 * s_], fill=(150, 160, 175), width=6 * s_); E(40, 0, 56, 16, t)
        R(16, 18, 80, 68, (135, 145, 165)); R(22, 30, 74, 52, (15, 18, 30))
        eye = random.choice([(0, 230, 255), (255, 60, 180), (120, 255, 90)])
        E(28, 34, 42, 48, eye); E(54, 34, 68, 48, eye); R(10, 74, 86, 150, t); R(30, 90, 66, 114, eye)
    else:  # فضائيون
        c = random.choice([(110, 220, 90), (60, 200, 180), (170, 130, 235), (150, 235, 120)])
        R(20, 74, 76, 150, t); P(c, (36, 60), (60, 60), (56, 82), (40, 82))
        E(6, 8, 90, 62, c); E(24, 30, 72, 76, c)
        for s in (1, -1):
            P((8, 8, 12), (48 - 33 * s, 30), (48 - 20 * s, 26), (48 - 5 * s, 52), (48 - 14 * s, 58), (48 - 30 * s, 46))
            E(46 - 22 * s, 34, 52 - 22 * s, 40, (255, 255, 255))
        if random.random() < .4:
            d.line([x + 48 * s_, y + 14 * s_, x + 60 * s_, y - 4 * s_], fill=c, width=5 * s_); E(54, -10, 68, 4, c)

for i in range(1, 6):
    for name, cols in TEAM.items():
        im = Image.new("RGB", (2048, 296), (10, 10, 16)); d = ImageDraw.Draw(im)
        for k in range(20):
            if random.random() < .9:
                fig(d, i, k * 102 + random.randint(0, 6), random.randint(12, 30), random.choice(cols))
        im.resize((512, 74), Image.LANCZOS).save(f"map{i}_{name}.png", optimize=True)

# مشجّع عملاق لكل ملعب (يقف في المدرجات)
for i in range(1, 6):
    im = Image.new("RGBA", (400, 660), (0, 0, 0, 0))
    fig(ImageDraw.Draw(im), i, 8, 48, [(200, 40, 40), (40, 110, 230), (230, 115, 20), (50, 160, 80), (40, 110, 230)][i - 1], 4)
    im.save(f"map{i}_fan.png", optimize=True)
