"""Takes the status bar and Samsung's edge handle out of Android screenshots.

    python tools/store/clean_android.py <in.png> <out.png>
"""
import sys
from PIL import Image


def clean(src, dst):
    im = Image.open(src).convert('RGB')
    w, h = im.size
    bar = round(h * (.042 if h / w > 2 else .036))
    im.paste(im.crop((0, bar, w, bar + 1)).resize((w, bar)), (0, 0))
    edge = round(w * .016)
    box = (w - edge, round(h * .26), w, round(h * .47))
    # Row by row: the plain background if there is one, so letters don't smear,
    # otherwise (a poster) the pixel beside it.
    for y in range(box[1], box[3]):
        near = [im.getpixel((x, y)) for x in range(w - edge * 10, w - edge)]
        light = max(near, key=sum)
        plain = sum(sum(light) - sum(p) < 60 for p in near) > len(near) * .45
        im.paste(light if plain else near[-1], (w - edge, y, w, y + 1))
    im.save(dst, optimize=True)


if __name__ == '__main__':
    clean(*sys.argv[1:3])
