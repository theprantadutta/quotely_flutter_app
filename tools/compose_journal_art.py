"""Draw the original chapter vignettes and reading panoramas.

Pillow shapes have hard edges, so everything is drawn at [SS] times the
design size and scaled down, which leaves clean discs and ridges.
"""
from pathlib import Path
from math import cos, exp, pi, sin
from random import Random

from PIL import Image, ImageDraw

SS = 3
LAKE = (3600, 750)  # 245dp tall on a 3x phone


class Pen:
    """An ImageDraw whose coordinates and widths are in design pixels."""

    def __init__(self, im):
        self.d = ImageDraw.Draw(im)

    def __getattr__(self, name):
        def scale(v):
            if isinstance(v, (int, float)):
                return v * SS
            return [scale(p) for p in v] if isinstance(v[0], (int, float)) else [tuple(scale(p)) for p in v]

        def call(points, *args, **kw):
            if name == 'line' and len(args) > 1:
                args = (args[0], args[1] * SS)
            if name == 'rounded_rectangle':
                args = (args[0] * SS, *args[1:])
            if name == 'arc':
                args = (*args[:3], args[3] * SS)
            if 'width' in kw:
                kw['width'] *= SS
            return getattr(self.d, name)(scale(points), *args, **kw)

        return call


root = Path(__file__).resolve().parents[1] / 'assets' / 'brand' / 'app'


def panorama(night):
    # The middle 42% survives the narrowest portrait crop.
    rng = Random(47)
    width, height = 2880, 600
    im = Image.new('RGB', (width * SS, height * SS))
    d = Pen(im)
    if night:
        sky = ['171623', '393359', 'B57583', '53416B', '171623']
        hills = ['946781', '62527C', '40395C', '282842', '171623']
        sun, bird = '#FFE9C7', '#E4DBFA'
    else:
        sky = ['FAF6F0', 'FFE1BD', 'F8A882', '89B8B2', 'FAF6F0']
        hills = ['E28D72', 'AF6264', '754860', '463E59', '272034']
        sun, bird = '#ED6143', '#714650'
    stops = [0, 180, 355, 374, 599]
    for a,b,start,end in zip(sky,sky[1:],stops,stops[1:]):
        for y in range(start * SS, (end + 1) * SS):
            t = min(1, (y / SS - start) / (end - start))
            rgb = tuple(round((1-t)*u+t*v) for u,v in zip(bytes.fromhex(a),bytes.fromhex(b)))
            d.d.line((0, y, width * SS, y), rgb)
    if night:
        for _ in range(135):
            x,y = rng.randrange(width),rng.randint(15,248)
            r = rng.choice([1,1,2,3])
            d.ellipse((x-r,y-r,x+r,y+r), '#F1D9CB')
    d.ellipse((1352,70,1528,246),sun)
    for i in range(3):
        ridge = []
        for x in range(0,width+1,4):
            distance = abs(x-width/2)
            y = 287+i*33 - min(distance/610,1)*112 + 14*sin(x/58+i*2)+10*cos(x/34)+5*cos(x/14)
            y = max(y,268+i*32 - (distance/90)**2 * 7)
            ridge.append((x,round(y)))
        d.polygon(ridge+[(width,369),(0,369)],'#'+hills[i])
    for i in range(54):
        y = rng.randint(372,526)
        x = 1440+rng.randint(-76,76)
        d.line((x,y,x+rng.randint(5,78),y),sun,rng.randint(1,3))
    for x,y in [(1170,152),(1224,127),(1253,166)]:
        d.line([(x-16,y-4),(x-5,y),(x,y+6),(x+9,y-3),(x+17,y-5)],bird,4)
    for side in [-1,1]:
        for layer in [3,4]:
            path=[]
            start = 165+(layer-3)*185+(40 if side<0 else 0)
            for u in range(start,1444,6):
                x = 1440 + side*u
                y = 420 + (layer-3)*102 - min(155,(u-start)*.35) + 16*sin(x/84)
                path.append((x,y))
                h = rng.uniform(12,104)*min(1,(u-start)/235)
                for n in range(3):
                    r = h*(.10+.035*n)
                    base = y-h*(.47-.25*n)
                    d.polygon([(x-r,base),(x,base-.53*h),(x+r,base)],'#'+hills[layer])
            # The far bank runs out of frame; the near one curves into the mist.
            if layer == 3:
                low = [(path[-1][0], 615), path[0]]
            else:
                tip = path[0][1]
                low = [(1440 + side * u, tip + 92 * (1 - exp(-(u - start) / 120)))
                       for u in range(1443, start, -12)]
            d.polygon(path + low, '#' + hills[layer])
    # Blend the shore into the controls without a hard horizon at the bottom.
    mask = Image.new('L', im.size)
    m = ImageDraw.Draw(mask)
    for y in range(500 * SS, height * SS):
        m.line((0, y, width * SS, y), round(255 * min(1, (y / SS - 500) / 99) ** .84))
    im.paste('#'+sky[-1], (0, 0, *im.size), mask)
    im.resize(LAKE, Image.LANCZOS).save(root / ('lake-night.png' if night else 'lake-day.png'), optimize=True)


def vignette(kind,night):
    im = Image.new('RGBA', (480 * SS, 360 * SS))
    d = Pen(im)
    ink,paper,red,gold,mint = (('#ECDFF3','#252435','#FA917C','#FFD18A','#95D6C9')
        if night else ('#382B51','#FFFAEE','#D7533E','#F2A545','#328D88'))
    def star(x,y,r,color):
        d.polygon([(x,y-r),(x+r*.22,y-r*.22),(x+r,y),(x+r*.22,y+r*.22),
                   (x,y+r),(x-r*.22,y+r*.22),(x-r,y),(x-r*.22,y-r*.22)],color)
    if kind == 'settings':
        for y,x,c in [(84,185,red),(175,292,gold),(266,147,mint)]:
            d.rounded_rectangle((92,y,388,y+21),10,ink)
            d.ellipse((x-39,y-29,x+39,y+49),c,outline=paper,width=6)
    elif kind == 'search':
        d.line((264,211,367,309),red,47)
        d.ellipse((95,41,305,251),mint,outline=ink,width=18)
        d.arc((135,81,265,211),185,262,paper,14)
        star(218,165,38,gold)
    elif kind == 'reminders':
        d.ellipse((207,26,273,94),red)
        d.ellipse((202,232,278,311),ink)
        d.pieslice((127,58,353,282),180,360,gold)
        d.polygon([(127,169),(353,169),(380,251),(100,251)],gold)
        d.rounded_rectangle((88,232,392,264),15,red)
        d.arc((164,95,316,247),187,240,paper,12)
    elif kind == 'support':
        d.polygon([(219 + 8.6 * 16 * sin(a) ** 3,
                    182 - 8.6 * (13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a)))
                   for a in (2 * pi * i / 180 for i in range(180))], red)
        star(219,196,46,paper)
        star(345,275,37,gold)
    elif kind == 'detail':
        # Opening quotes: a round bowl with a tail that tapers up and over.
        for x, c in [(96, mint), (247, red)]:
            d.ellipse((x, 168, x + 124, 292), c)
            outer = [(x + 122 * t ** 2, 232 - 150 * sin(pi / 2 * t)) for t in (i / 40 for i in range(41))]
            inner = [(x + 122 - 64 * cos(pi / 2 * t), 96 + 110 * (1 - sin(pi / 2 * t)) + 14)
                     for t in (i / 40 for i in range(41))]
            d.polygon(outer + inner[::-1], c)
    elif kind == 'saved':
        for i,(x,c,w) in enumerate([(63,mint,324),(102,red,306),(75,gold,275)]):
            y = 256-i*79
            d.rounded_rectangle((x,y,x+w,y+75),32,c)
            d.rounded_rectangle((x+63,y+10,x+w+2,y+65),18,paper)
            for j in [24,37,50]:
                d.line((x+82,y+j,x+w-7,y+j),ink,2)
            d.line((x+36,y+12,x+36,y+63),paper,5)
        d.polygon([(238,134),(281,134),(281,226),(260,202),(238,226)],red)
        d.arc((132,5,230,151),200,280,mint,7)
        d.ellipse((115,29,161,59),mint)
        d.ellipse((148,57,204,84),mint)
    elif kind == 'people':
        for x,y,c in [(39,88,mint),(255,61,gold),(157,120,red)]:
            d.ellipse((x,y,x+173,y+173),c,outline=paper,width=8)
            d.ellipse((x+54,y+33,x+119,y+98),paper)
            d.chord((x+29,y+104,x+144,y+195),180,360,paper)
    elif kind == 'facts':
        d.ellipse((119,57,364,302),gold)
        d.chord((119,57,364,302),22,158,red)
        d.arc((58,41,417,307),10,154,ink,10)
        d.ellipse((53,85,103,135),mint)
        d.ellipse((305,88,332,115),paper)
    else:
        d.rounded_rectangle((80,95,405,290),20,ink)
        d.rectangle((101,132,384,252),red)
        d.polygon([(211,154),(211,230),(274,192)],paper)
        for x in range(102,391,40):
            for y in [105,263]:
                d.rectangle((x,y,x+21,y+16),paper)
    for x,y,r in [(377,45,36),(71,49,18),(421,213,24),(265,24,12)]:
        star(x,y,r,ink)
    im.resize((480, 360), Image.LANCZOS).save(root / (kind+('-night' if night else '-day')+'.png'), optimize=True)


if __name__ == '__main__':
    for dark in [False,True]:
        panorama(dark)
        for chapter in ['people','saved','facts','scenes','support','settings','search','reminders','detail']:
            vignette(chapter,dark)
