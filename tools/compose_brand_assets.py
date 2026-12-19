"""Build the Reading Room identity and synchronize mobile image sets."""
import os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

APP = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
B = os.path.join(APP, 'assets', 'brand')
WORDMARK = os.path.join(APP, 'assets', 'fonts', 'Newsreader-Medium.ttf')
S = 1024
# The page and ink of lib/theme/tokens.dart, so launch runs into the first page.
PAPER, INK = '#FAF6F0', '#272034'
NIGHT, CREAM = '#171623', '#FCF5EC'

def hexc(h, a=255):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)

def ground(dark=False, size=S, adaptive=False, height=None, banner=False):
    """The dawn (or night) sky of the icon; banners also get sun and ridges."""
    height = height or size
    sky, horizon, far, mid, forest = (
        ('#171623', '#6A4F78', '#946781', '#40395C', '#0F0E19') if dark else
        ('#FAF6F0', '#FFC79C', '#E28D72', '#754860', '#272034'))
    # Pillow shapes have hard edges: draw at 3x and scale down.
    final = (size, height)
    size, height = size * 3, height * 3
    img = Image.new('RGBA', (size, height))
    d = ImageDraw.Draw(img)
    span = 2 / 3 if adaptive else 1
    def xy(x, y):
        return round(size * (.5 + (x-.5)*span)), round(height * (.5 + (y-.5)*span))
    for y in range(height):
        t = min(1, max(0, (y/height-.5)/span+.5)/.75)
        d.line((0,y,size,y), fill=tuple(round(a+(b-a)*t) for a,b in zip(hexc(sky),hexc(horizon))))
    if not banner:
        return img.resize(final, Image.LANCZOS)
    r = min(size,height) * span * .11
    x,y = xy(.73,.66)
    d.ellipse((x-r,y-r,x+r,y+r),fill='#FFE9C7' if dark else '#ED6143')
    for c,points in [
        (far,[(-.5,.58),(.1,.69),(.32,.57),(.55,.74),(.85,.62),(1.5,.48)]),
        (mid,[(-.5,.48),(.12,.64),(.52,.82),(.84,.67),(1.5,.59)]),
        (forest,[(-.5,.68),(.18,.76),(.45,.87),(.77,.78),(1.5,.49)])]:
        d.polygon([xy(*p) for p in points+[ (1.5,1.5),(-.5,1.5)]],fill=c)
    return img.resize(final, Image.LANCZOS)

# The logo: the sun coming up between two pages, in a 100 x 100 box.
# The same numbers are in drawable/launch_mark.xml, LaunchScene.kt and
# LaunchScene.swift: change all four together.
SUN = (50, 38, 17)
PAGE = [(50, 47), (42, 38), (27, 36), (14, 41), (14, 73), (27, 68), (42, 70), (50, 79)]
BOOK_W = 72
DAY = dict(sun='#ED6143', left=INK, right='#52364C', spine=PAPER)
DARK = dict(sun='#FFE9C7', left=CREAM, right='#958E9D', spine=NIGHT)

def page_outline():
    def curve(a, b, c, d, n=60):
        for i in range(n + 1):
            t = i / n; u = 1 - t
            yield tuple(u**3*a[k] + 3*u*u*t*b[k] + 3*u*t*t*c[k] + t**3*d[k] for k in (0, 1))
    return [*curve(*PAGE[:4]), *curve(*PAGE[4:])]

def book(size, width_frac, colors=DAY, mono=None):
    """The logo on a clear square, its pages [width_frac] of the side.

    [mono] draws a one-colour silhouette: the sun and the two pages are kept
    apart by clear gaps, since colour cannot separate them.
    """
    n = size * 4
    k = n * width_frac / BOOK_W
    at = lambda x, y: (n / 2 + (x - 50) * k, n / 2 + (y - 50) * k)
    im = Image.new('RGBA', (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    x, y, r = SUN
    d.ellipse([*at(x - r, y - r), *at(x + r, y + r)], fill=hexc(mono or colors['sun']))
    left = page_outline()
    right = [(100 - x, y) for x, y in left]
    for points, color in ((left, 'left'), (right, 'right')):
        points = [at(*q) for q in points]
        if mono:
            d.line(points + points[:2], fill=(0, 0, 0, 0), width=round(7 * k), joint='curve')
    for points, color in ((left, 'left'), (right, 'right')):
        d.polygon([at(*q) for q in points], fill=hexc(mono or colors[color]))
    gap = (2.0 if mono else .8) * k
    d.rectangle([n/2 - gap, at(0, 44)[1], n/2 + gap, at(0, 81)[1]],
                fill=(0, 0, 0, 0) if mono else hexc(colors['spine']))
    if not mono:
        # Trim the spine to the pages: it must not draw on the sun or the sky.
        mask = Image.new('L', (n, n), 0)
        m = ImageDraw.Draw(mask)
        m.ellipse([*at(x - r, y - r), *at(x + r, y + r)], fill=255)
        m.polygon([at(*q) for q in left], fill=255)
        m.polygon([at(*q) for q in right], fill=255)
        im.putalpha(mask)
        sun_tip = at(0, 47)[1]
        d = ImageDraw.Draw(im)
        d.rectangle([n/2 - gap, at(0, 44)[1], n/2 + gap, sun_tip], fill=hexc(colors['sun']))
    return im.resize((size, size), Image.LANCZOS)

def place(canvas, *args, **kwargs):
    """[canvas] with the logo in its centre (canvases here are square)."""
    out = canvas.copy()
    out.alpha_composite(book(canvas.width, *args, **kwargs))
    return out

def rounded(im):
    w = im.width * 4
    mask = Image.new('L', (w, w), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, w - 1, w - 1], radius=int(w * 0.225), fill=255)
    mask = mask.resize(im.size, Image.LANCZOS)
    out = Image.new('RGBA', im.size, (0, 0, 0, 0))
    out.paste(im, (0, 0), mask)
    return out

def circle(im):
    mask = Image.new('L', (im.width * 4, im.height * 4), 0)
    ImageDraw.Draw(mask).ellipse([0, 0, mask.width - 1, mask.height - 1], fill=255)
    mask = mask.resize(im.size, Image.LANCZOS)
    out = Image.new('RGBA', im.size, (0, 0, 0, 0))
    out.paste(im, (0, 0), mask)
    return out

def save(im, rel, size=None, rgb=False):
    path = os.path.join(B, rel.replace(chr(92), os.sep))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if size:
        im = im.resize((size, size) if isinstance(size, int) else size, Image.LANCZOS)
    (im.convert('RGB') if rgb else im).save(path, optimize=True)

# Pages' width as a fraction of the visible tile. Android's adaptive layer is
# 108dp showing the middle 72dp, so there the same visual size is
# MARK_W * 72/108 of the layer.
MARK_W = 0.70
ADAPTIVE_W = round(MARK_W * 72 / 108, 3)

light = place(ground(), MARK_W)
dark = place(ground(True), MARK_W, DARK)

# master
save(light, r'master\quotely-icon-light-square-1024.png', rgb=True)
save(dark, r'master\quotely-icon-dark-square-1024.png', rgb=True)
save(rounded(light), r'master\quotely-icon-light-1024.png')
save(rounded(dark), r'master\quotely-icon-dark-1024.png')
bare = Image.new('RGBA', (S, S), (0, 0, 0, 0))
save(place(bare, 0.90), r'master\quotely-mark-ink-1024.png')
save(place(bare, 0.90, DARK), r'master\quotely-mark-cream-1024.png')

# android
A = 432
save(ground(size=A, adaptive=True), r'android\adaptive\ic_launcher_background.png')
fg_bare = Image.new('RGBA', (A, A), (0, 0, 0, 0))
# Adaptive safe zone is the central 66/108; keep the mark well inside it.
save(place(fg_bare, ADAPTIVE_W), r'android\adaptive\ic_launcher_foreground.png')
save(place(fg_bare, ADAPTIVE_W, DARK), r'android\adaptive\ic_launcher_foreground_dark.png')
save(place(fg_bare, ADAPTIVE_W, mono='#FFFFFF'), r'android\adaptive\ic_launcher_monochrome.png')
for d, px in [('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192)]:
    save(rounded(light), rf'android\mipmap-{d}\ic_launcher.png', px)
    save(circle(light), rf'android\mipmap-{d}\ic_launcher_round.png', px)
for d, px in [('mdpi', 24), ('hdpi', 36), ('xhdpi', 48), ('xxhdpi', 72), ('xxxhdpi', 96)]:
    n = Image.new('RGBA', (px * 4, px * 4), (0, 0, 0, 0))
    # Android's notification live area is 20dp of the 24dp icon: keep a margin.
    save(place(n, 0.92, mono='#FFFFFF'), rf'android\drawable-{d}\ic_notification.png', px)
save(light, r'android\playstore-icon-512.png', 512, rgb=True)

# ios (square, opaque: iOS applies the mask)
for px in [20, 29, 40, 58, 60, 76, 80, 87, 120, 152, 167, 180]:
    save(light, rf'ios\AppIcon-{px}.png', px, rgb=True)
save(light, r'ios\AppIcon-1024.png', rgb=True)
# iOS 18 dark and tinted: transparent, glyph only; iOS supplies the ground.
save(place(Image.new('RGBA', (S, S), (0, 0, 0, 0)), MARK_W, DARK), r'ios\AppIcon-1024-dark.png')
save(place(Image.new('RGBA', (S, S), (0, 0, 0, 0)), MARK_W, mono='#FFFFFF'), r'ios\AppIcon-1024-tinted.png')

# iOS launch screen: the page colour and the still logo, 112pt wide in a 256pt
# canvas, exactly where LaunchScene.swift takes over. Android draws the same
# logo from drawable/launch_mark.xml.
LAUNCH_W = 112 / 256
for colors, ground_color, name in [(DAY, PAPER, 'day'), (DARK, NIGHT, 'night')]:
    save(place(bare, LAUNCH_W, colors), f'splash/mark-{name}.png')
    save(Image.new('RGB', (64, 64), ground_color), f'splash/page-{name}.png', rgb=True)

# wordmarks and lockups, set in the display serif
def wordmark(w, h, color, bg=None):
    im = Image.new('RGBA', (w, h), hexc(bg) if bg else (0, 0, 0, 0))
    font = ImageFont.truetype(WORDMARK, int(h * 0.68))
    d = ImageDraw.Draw(im)
    l, t, r, b = d.textbbox((0, 0), 'Quotely', font=font)
    d.text(((w - (r - l)) / 2 - l, (h - (b - t)) / 2 - t), 'Quotely', font=font, fill=hexc(color))
    return im

save(wordmark(1200, 360, INK), r'logo\wordmark-ink-1200x360.png')
save(wordmark(1200, 360, CREAM), r'logo\wordmark-cream-1200x360.png')
for name, bg, col, icon in [('light', PAPER, INK, light), ('dark', NIGHT, CREAM, dark)]:
    lock = Image.new('RGBA', (1600, 400), hexc(bg))
    lock.alpha_composite(rounded(icon).resize((280, 280), Image.LANCZOS), (80, 60))
    font = ImageFont.truetype(WORDMARK, 220)
    d = ImageDraw.Draw(lock)
    l, t, r, b = d.textbbox((0, 0), 'Quotely', font=font)
    d.text((420 - l, (400 - (b - t)) / 2 - t), 'Quotely', font=font, fill=hexc(col))
    save(lock, rf'logo\lockup-{name}-1600x400.png', rgb=True)

# The only brand files the app loads at runtime; everything else is a
# build-time input and is not bundled.
save(rounded(light), r'app\logo-512.png', 512)
save(circle(light), r'app\avatar-256.png', 256)


save(rounded(dark),'app/logo-night.png',512)
save(circle(dark),'app/avatar-night.png',256)

# Preserve every catalog slot, including legacy sizes and platform scale factors.
def sync(path, src):
    with Image.open(path) as current:
        size = current.size
    with Image.open(Path(B)/src) as original:
        if 'background' in path.name.lower() and src.startswith('splash/'):
            size = original.size
        original.resize(size, Image.LANCZOS).save(path, optimize=True)

for path in (Path(APP)/'android/app/src/main/res').glob('*/*.png'):
    folder = path.parent.name
    name = path.name
    if name in ('ic_launcher.png','ic_launcher_round.png','ic_notification.png'):
        sync(path, f'android/{folder}/{name}')
    elif name.startswith('ic_launcher_'):
        sync(path, f'android/adaptive/{name}')
for path in (Path(APP)/'ios/Runner/Assets.xcassets').glob('*/*.png'):
    name = path.name.lower()
    if name.startswith('icon-app'):
        suffix = '-tinted' if 'tinted' in name else '-dark' if 'dark' in name else ''
        sync(path, f'ios/AppIcon-1024{suffix}.png')
    elif 'background' in name:
        sync(path,'splash/page-night.png' if 'dark' in name else 'splash/page-day.png')
    elif 'launchimage' in name:
        sync(path,'splash/mark-night.png' if 'dark' in name else 'splash/mark-day.png')


# Wide store surfaces keep the wordmark above the ridges and clear of masks.
for width, height, dest in [
    (1024, 500, 'quotely-feature-graphic.png'),
    (1280, 720, 'store/quotely-video-thumbnail-1280x720.png'),
]:
    banner = ground(size=width, height=height, banner=True)
    letters = wordmark(width, round(height*.44), INK)
    banner.alpha_composite(letters, (0, round(height*.1)))
    save(banner, dest, rgb=True)
