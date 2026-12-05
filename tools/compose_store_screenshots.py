"""Compose Play Store screenshots in the "three planes" style.

Back: one or two words, huge, in the display serif, edge to edge.
Middle: the phone screenshot, overlapping the lower half of the words.
Front: a tiny mono caption and the Quotely mark. Nothing in between.

Usage (from quotely_flutter_app):
    python -I tools/compose_store_screenshots.py <shots_dir> <out_dir>

<shots_dir> holds raw device captures named as in SHOTS below.
Output: 1080x1920 PNGs, ready for Play Console (or a store listing experiment).
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONTS = ROOT / "assets" / "fonts"
SERIF = FONTS / "InstrumentSerif-Regular.ttf"
MONO = FONTS / "IBMPlexMono-Medium.ttf"
LOGO = ROOT / "assets" / "brand" / "app" / "logo-512.png"

W, H = 1080, 1920
PAPER = (243, 238, 229)
INK = (29, 25, 21)
MUTE = (111, 102, 91)

# (capture file, big words (one per line), tiny caption)
SHOTS = [
    ("today.png", ["Today."], "ONE QUOTE A DAY · EVEN OFFLINE"),
    ("author.png", ["Orwell"], "EVERY AUTHOR, SOURCED AND CHECKED"),
    ("title.png", ["Scenes"], "LINES FROM MOVIES, TV AND ANIME"),
    ("facts.png", ["True?"], "A DAILY FACT GAME · TEN A DAY"),
    ("saved.png", ["Yours."], "SAVE WHAT STAYS WITH YOU"),
    ("foryou.png", ["For you"], "PICKED FROM WHAT YOU LOVE"),
]


def fit_font(path, words, max_w, start=900, floor=200):
    """Largest size where the widest line fits max_w."""
    size = start
    while size > floor:
        font = ImageFont.truetype(str(path), size)
        widest = max(font.getbbox(w)[2] - font.getbbox(w)[0] for w in words)
        if widest <= max_w:
            return font
        size -= 10
    return ImageFont.truetype(str(path), floor)


def rounded(im, radius):
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, *im.size), radius, fill=255)
    out = im.copy()
    out.putalpha(mask)
    return out


def clean_status_bar(shot):
    """Cover the device status bar (clock, USB, battery) with the pixel row
    just under it, stretched up: the page background is a soft blur, so a
    single row extends it cleanly."""
    bar = round(shot.height * 0.041)  # 96px on a 2340px capture
    row = shot.crop((0, bar + 1, shot.width, bar + 2))
    shot.paste(row.resize((shot.width, bar + 1)), (0, 0))
    return shot


def phone(shot_path, width):
    """The capture in a thin ink bezel with rounded corners."""
    shot = clean_status_bar(Image.open(shot_path).convert("RGB"))
    scale = width / shot.width
    shot = shot.resize((width, round(shot.height * scale)), Image.LANCZOS)
    bezel = 16
    frame = Image.new("RGBA", (shot.width + 2 * bezel, shot.height + 2 * bezel), (0, 0, 0, 0))
    body = rounded(Image.new("RGB", frame.size, INK), 78)
    frame.alpha_composite(body)
    frame.alpha_composite(rounded(shot, 62), (bezel, bezel))
    return frame


def compose(shot_path, words, caption, out_path):
    canvas = Image.new("RGBA", (W, H), PAPER + (255,))
    draw = ImageDraw.Draw(canvas)

    # Back plane: the words, as wide as the canvas allows.
    font = fit_font(SERIF, words, W - 110)
    line_h = int(font.size * 0.86)
    y = 150
    for w in words:
        box = font.getbbox(w)
        x = (W - (box[2] - box[0])) // 2 - box[0]
        draw.text((x, y - box[1] + 10), w, font=font, fill=INK)
        y += line_h

    # Middle plane: the phone, over the lower part of the words.
    ph = phone(shot_path, 760)
    shadow = Image.new("RGBA", ph.size, (0, 0, 0, 0))
    shadow.paste((0, 0, 0, 70), mask=ph.split()[3])
    shadow = shadow.filter(ImageFilter.GaussianBlur(28))
    px = (W - ph.width) // 2
    # Covers only the foot of the last line, so the words stay readable.
    py = 150 + int(line_h * (len(words) - 1)) + int(font.size * 0.80)
    canvas.alpha_composite(shadow, (px, py + 24))
    canvas.alpha_composite(ph, (px, py))

    # Front plane: tiny caption and the mark on a paper band at the top.
    mono = ImageFont.truetype(str(MONO), 30)
    logo = Image.open(LOGO).convert("RGBA").resize((54, 54), Image.LANCZOS)
    canvas.alpha_composite(rounded(logo, 13), (72, 64))
    draw.text((142, 74), "QUOTELY", font=mono, fill=INK)
    cap_w = draw.textlength(caption, font=mono)
    # Caption on a paper band at the foot, over the bottom of the phone.
    band_y = H - 110
    draw.rectangle((0, band_y - 40, W, H), fill=PAPER)
    draw.text(((W - cap_w) / 2, band_y), caption, font=mono, fill=INK)

    canvas.convert("RGB").save(out_path, optimize=True)


def main():
    if len(sys.argv) != 3:
        print(__doc__)
        sys.exit(1)
    shots, out = Path(sys.argv[1]), Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    for i, (name, words, caption) in enumerate(SHOTS, 1):
        src = shots / name
        if not src.exists():
            print(f"skip {name}: not found")
            continue
        dest = out / f"quotely-{i:02d}.png"
        compose(src, words, caption, dest)
        print(f"wrote {dest}")


if __name__ == "__main__":
    main()
