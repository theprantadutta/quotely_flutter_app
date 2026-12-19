"""Builds the store images from plain app screenshots.

    python tools/store/render.py play play-tablet     (Windows or Mac)
    python tools/store/render.py iphone ipad          (after the Mac captures)

Needs Pillow and Google Chrome. The design is in art.html, the words are in
FRAMES below. Every input folder uses the same file names, so a new set of
screenshots only has to replace the files:

    for_you_light  scenes_light  legends_light
    facts_light    saved_light   browse_light
"""
import json, os, shutil, subprocess, sys, tempfile
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent

# screenshot, headline, line under it
FRAMES = [
    ('for_you_light', 'Wisdom, one line at a time', 'A new quote every morning'),
    ('scenes_light', 'Lines from the stories you love', 'Movies, TV, anime, games and cartoons'),
    ('legends_light', 'Doubted then. Celebrated now.', 'A new unsung legend every week'),
    ('facts_light', 'Ten facts a day. Which are true?', 'A quick game with a daily score'),
    ('saved_light', 'Keep the lines that stay with you', 'Your saved lines open offline too'),
    ('browse_light', 'Find your favorite stories', 'Follow a title to catch its new lines'),
]
BANNER = ['for_you_light', 'scenes_light', 'legends_light']

# input folder, output folder, file prefix, size, device corner radius
SETS = {
    'play': ('screenshots', 'play_store_screenshots', 'quotely', (1080, 1920), .045),
    'play-tablet': ('tablet_screenshots', 'play_store_tablet_screenshots', 'quotely-tablet', (1440, 2560), .026),
    'iphone': ('ios_screenshots', 'ios_app_store_screenshots', 'quotely-ios', (1320, 2868), .062),
    'ipad': ('ipad_screenshots', 'ipad_app_store_screenshots', 'quotely-ipad', (2064, 2752), .026),
}
# set they belong to: file, size, headline size, phone height
BANNERS = {
    'play': [('assets/brand/quotely-feature-graphic.png', (1024, 500), .085, 1.02),
             ('assets/brand/store/quotely-video-thumbnail-1280x720.png', (1280, 720), .085, .92)],
    'iphone': [('quotely-appstore-header-3840x1646.png', (3840, 1646), .085, 1.05),
               ('quotely-appstore-search-result-3840x2560.png', (3840, 2560), .085, .82)],
}


def chrome():
    for c in (os.environ.get('CHROME'),
              '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
              r'C:\Program Files\Google\Chrome\Application\chrome.exe',
              r'C:\Program Files (x86)\Google\Chrome\Application\chrome.exe',
              '/usr/bin/google-chrome'):
        if c and Path(c).exists():
            return c
    sys.exit('Google Chrome not found. Set CHROME to its path.')


def render(art, out):
    """Draws one image with a private, headless Chrome."""
    w, h = art['width'], art['height']
    page = HERE / f'.render-{os.getpid()}.html'
    page.write_text((HERE / 'art.html').read_text('utf8').replace(
        '<script>', f'<script>window.ART={json.dumps(art)};</script><script>', 1), 'utf8')
    tmp = tempfile.mkdtemp()
    try:
        # Not TemporaryDirectory: Python 3.9 on the Mac cannot ignore cleanup errors.
        shot = Path(tmp) / 'shot.png'
        # Chrome can report a shorter page than its window: render taller, then cut.
        subprocess.run([chrome(), '--headless=new', '--disable-gpu', '--hide-scrollbars',
                        '--allow-file-access-from-files', f'--user-data-dir={tmp}/profile',
                        f'--window-size={w},{h + 200}', '--virtual-time-budget=4000',
                        f'--screenshot={shot}', page.as_uri()],
                       check=True, capture_output=True, timeout=120)
        out.parent.mkdir(parents=True, exist_ok=True)
        # The stores want no transparency.
        Image.open(shot).convert('RGB').crop((0, 0, w, h)).save(out, optimize=True)
    finally:
        page.unlink()
        shutil.rmtree(tmp, ignore_errors=True)
    print(out.relative_to(ROOT), f'{w}x{h}')


def build(name):
    src, dst, prefix, (w, h), corner = SETS[name]
    path = lambda n: ROOT / src / f'{n}.png'
    missing = [n for n, *_ in FRAMES if not path(n).exists()]
    if missing:
        sys.exit(f'{src} has no {", ".join(missing)}')
    size = Image.open(path(FRAMES[0][0])).size
    base = dict(ratio=size[0] / size[1], round=corner)
    for i, (shot, title, sub) in enumerate(FRAMES):
        render(dict(base, kind='frame', width=w, height=h, count=len(FRAMES), index=i, title=title,
                    sub=sub, shots=[path(shot).as_uri()]),
               ROOT / dst / f'{prefix}-{i + 1:02}.png')
    for file, (bw, bh), letter, phone in BANNERS.get(name, []):
        render(dict(base, kind='banner', width=bw, height=bh, count=1, index=0, title='Quotely',
                    sub=FRAMES[0][1], type=letter, phone=phone,
                    shots=[path(n).as_uri() for n in BANNER]), ROOT / file)


if __name__ == '__main__':
    names = sys.argv[1:]
    if not names or any(n not in SETS for n in names):
        sys.exit(__doc__)
    for n in names:
        build(n)
