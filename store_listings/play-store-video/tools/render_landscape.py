"""Quotely Play Store promo video, LANDSCAPE 1920x1080, light mode.

The Reading Room look: the store art's morning valley, the phone recording
on the right in an ink frame, captions on the left (a mono eyebrow, a
Newsreader title, a quiet Manrope subtitle). The valley is drawn by
tools/store/art.html through headless Chrome.

Usage: python render_landscape.py <ffmpeg.exe> <scenes.json> <music> <out.mp4>
"""

import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "tools" / "store"))
import render as store_art  # noqa: E402

D = Path(__file__).resolve().parent
APP = D.parents[2]
FONTS = APP / "assets" / "fonts"
FF, SCENES, MUSIC, OUT = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
W, H = 1920, 1080

# Reading Room day palette (lib/theme/tokens.dart)
PAPER = (255, 253, 249)
INK = (39, 32, 52)
MUTE = (88, 76, 98)
ACC = (163, 61, 57)

INTRO, OUTRO, FADE = 2.8, 4.8, 0.35

# Phone on the right
PH = 960
BAR = 96  # the status bar, cut off the top of the recording
PW = round(PH * 1080 / (2340 - BAR) / 2) * 2
PX, PY = 1210, (H - PH) // 2
RADIUS = 44
BEZEL = 14
CAP_X, CAP_W = 150, 900


def font(name, size):
    return ImageFont.truetype(str(FONTS / name), size)


SERIF = "Newsreader-Medium.ttf"
MONO = "IBMPlexMono-SemiBold.ttf"
SANS = "Manrope-Medium.ttf"
SANS_SEMI = "Manrope-SemiBold.ttf"


def wrap(draw, text, f, width):
    lines, cur = [], ""
    for word in text.split():
        trial = f"{cur} {word}".strip()
        if draw.textlength(trial, font=f) <= width:
            cur = trial
        else:
            lines.append(cur)
            cur = word
    return lines + [cur]


def spaced(draw, xy, text, f, fill, spacing, anchor="lm"):
    x, y = xy
    for ch in text:
        draw.text((x, y), ch, font=f, fill=fill, anchor=anchor)
        x += draw.textlength(ch, font=f) + spacing
    return x


def spaced_width(draw, text, f, spacing):
    return sum(draw.textlength(c, font=f) + spacing for c in text) - spacing


def eyebrow(draw, x, y, label, size=30):
    """The feature graphic's '● QUOTES · SCENES · FACTS' line."""
    r = size * 0.24
    draw.ellipse((x, y - r, x + 2 * r, y + r), fill=ACC)
    spaced(draw, (x + 2 * r + 22, y), label.upper(), font(MONO, size), INK, size * 0.28)


_BG = {}


def background(sun=(0.53, 0.115)):
    """The valley from the store screenshots, without phones or words."""
    if sun not in _BG:
        out = D / ".valley.png"
        store_art.render(dict(kind="banner", width=W, height=H, count=1, index=0,
                              horizon=0.98, sun=sun), out)
        _BG[sun] = Image.open(out).convert("RGB")
        out.unlink()
    return _BG[sun].copy()


def caption_png(i, chip, title, sub):
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ft, fs = font(SERIF, 104), font(SANS, 42)
    tlines = wrap(d, title, ft, CAP_W)
    slines = wrap(d, sub, fs, CAP_W - 60)[:3]
    block = 40 + 46 + len(tlines) * 112 + 50 + len(slines) * 62
    y = (H - block) // 2 - 90  # clear of the ridges
    eyebrow(d, CAP_X, y + 20, chip)
    y += 40 + 46
    for line in tlines:
        d.text((CAP_X - 4, y), line, font=ft, fill=INK)
        y += 112
    y += 50
    for line in slines:
        d.text((CAP_X, y), line, font=fs, fill=MUTE)
        y += 62
    p = D / f"lcap{i}.png"
    img.save(p)
    return p


def phone_assets():
    bg = background()
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        (PX - BEZEL + 10, PY - BEZEL + 30, PX + PW + BEZEL + 10, PY + PH + BEZEL + 30),
        radius=RADIUS + BEZEL, fill=(39, 32, 52, 90))
    shadow = shadow.filter(ImageFilter.GaussianBlur(34))
    bg.paste(shadow, (0, 0), shadow)
    ImageDraw.Draw(bg).rounded_rectangle(
        (PX - BEZEL, PY - BEZEL, PX + PW + BEZEL - 1, PY + PH + BEZEL - 1),
        radius=RADIUS + BEZEL, fill=INK)
    bg.save(D / "lstage.png")
    mask = Image.new("L", (PW, PH), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, PW - 1, PH - 1), radius=RADIUS, fill=255)
    mask.save(D / "lmask.png")


def logo(size):
    return Image.open(APP / "assets" / "brand" / "app" / "logo-512.png").convert("RGBA").resize(
        (size, size), Image.LANCZOS)


def card(name, build):
    img = background((0.86, 0.2))
    d = ImageDraw.Draw(img)
    build(img, d)
    p = D / f"{name}.png"
    img.save(p)
    return p


def intro(img, d):
    lg = logo(240)
    img.paste(lg, ((W - 240) // 2, 130), lg)
    d.text((W / 2, 480), "Quotely", font=font(SERIF, 150), fill=INK, anchor="mm")
    d.text((W / 2, 606), "Wisdom, one line at a time.", font=font(SERIF, 66), fill=INK, anchor="mm")
    label = "QUOTES · SCENES · FACTS"
    f = font(MONO, 32)
    w = spaced_width(d, label, f, 9) + 40
    eyebrow(d, (W - w) / 2, 706, label, 32)


def outro(img, d):
    lg = logo(190)
    img.paste(lg, (170, 100), lg)
    d.text((400, 195), "Quotely", font=font(SERIF, 130), fill=INK, anchor="lm")
    items = ["A quote, a scene and a fact every day", "True or false? A daily facts game",
             "Home-screen widgets", "Works offline. No ads."]
    fi = font(SANS, 46)
    y = 380
    for t in items:
        d.ellipse((182, y - 9, 200, y + 9), fill=ACC)
        d.text((232, y), t, font=fi, fill=INK, anchor="lm")
        y += 84
    bw, bh = 600, 140
    bx, by = 1170, 400
    d.rounded_rectangle((bx, by, bx + bw, by + bh), radius=bh // 2, fill=INK)
    d.text((bx + bw / 2, by + bh / 2), "Free on Google Play", font=font(SANS_SEMI, 50),
           fill=PAPER, anchor="mm")
    label = "QUOTES · SCENES · FACTS"
    f = font(MONO, 28)
    w = spaced_width(d, label, f, 8) + 34
    eyebrow(d, bx + (bw - w) / 2, by + bh + 70, label, 28)


def main():
    scenes = json.loads(Path(SCENES).read_text(encoding="utf-8"))["segments"]
    phone_assets()
    caps = [caption_png(i, s["chip"], s["title"], s["sub"]) for i, s in enumerate(scenes)]
    intro_p, outro_p = card("lintro", intro), card("loutro", outro)

    durs = [s["b"] - s["a"] for s in scenes]
    demo_len = sum(durs)
    total = INTRO + demo_len + OUTRO

    srcs = sorted({s["src"] for s in scenes})
    inputs, idx = [], {}
    for sp in srcs:
        idx[sp] = len(inputs) // 2
        inputs += ["-i", str(D / sp)]
    n_src = len(srcs)
    inputs += ["-loop", "1", "-i", str(D / "lstage.png")]
    inputs += ["-i", str(D / "lmask.png")]
    inputs += ["-loop", "1", "-t", str(INTRO), "-i", str(intro_p)]
    inputs += ["-loop", "1", "-t", str(OUTRO), "-i", str(outro_p)]
    cap0 = n_src + 4
    for p, du in zip(caps, durs):
        inputs += ["-loop", "1", "-t", f"{du:.3f}", "-i", str(p)]
    music_i = cap0 + len(scenes)
    inputs += ["-i", MUSIC]

    fc = []
    uses = {sp: [i for i, s in enumerate(scenes) if s["src"] == sp] for sp in srcs}
    for sp, ids in uses.items():
        k = idx[sp]
        outs = "".join(f"[r{i}]" for i in ids)
        # screenrecord stops writing on a still screen, so hold the last frame.
        hold = f"[{k}:v]fps=30,tpad=stop_mode=clone:stop_duration=30"
        fc.append(f"{hold},split={len(ids)}{outs}" if len(ids) > 1 else f"{hold}{outs}")
    for i, s in enumerate(scenes):
        fc.append(f"[r{i}]trim={s['a']}:{s['b']},setpts=PTS-STARTPTS[t{i}]")
    fc.append("".join(f"[t{i}]" for i in range(len(scenes))) + f"concat=n={len(scenes)}:v=1:a=0[rec]")
    fc.append(f"[rec]crop=1080:{2340 - BAR}:0:{BAR},scale={PW}:{PH}:flags=lanczos,format=rgba[ph]")
    fc.append(f"[{n_src + 1}:v]format=gray[mk]")
    fc.append("[ph][mk]alphamerge[phr]")
    fc.append(f"[{n_src}:v]fps=30,trim=0:{demo_len:.3f},setpts=PTS-STARTPTS[stg]")
    fc.append(f"[stg][phr]overlay={PX}:{PY}:shortest=1[a0]")
    last, t = "a0", 0.0
    for i, du in enumerate(durs):
        fades = f"fade=in:st=0:d={FADE}:alpha=1,fade=out:st={du - FADE:.3f}:d={FADE}:alpha=1"
        fc.append(f"[{cap0 + i}:v]format=rgba,{fades},setpts=PTS-STARTPTS+{t:.3f}/TB[c{i}]")
        fc.append(f"[{last}][c{i}]overlay=0:0:eof_action=pass[b{i}]")
        last, t = f"b{i}", t + du
    fc.append(f"color=c=0xA33D39:s={W}x6:r=30:d={demo_len:.3f}[bar]")
    fc.append(f"[{last}][bar]overlay=x='-{W}+{W}*t/{demo_len:.3f}':y={H - 6}:shortest=1,"
              f"format=yuv420p,setsar=1[demo]")
    fc.append(f"[{n_src + 2}:v]fps=30,format=yuv420p,fade=in:st=0:d=0.5,fade=out:st={INTRO - 0.4}:d=0.4,setsar=1[in]")
    fc.append(f"[{n_src + 3}:v]fps=30,format=yuv420p,fade=in:st=0:d=0.4,fade=out:st={OUTRO - 0.8}:d=0.8,setsar=1[out]")
    fc.append("[in][demo][out]concat=n=3:v=1:a=0[v]")
    fc.append(f"[{music_i}:a]atrim=0:{total:.3f},asetpts=PTS-STARTPTS,volume=0.9,"
              f"afade=in:st=0:d=1.0,afade=out:st={total - 2.5:.3f}:d=2.5[aud]")

    cmd = [FF, "-hide_banner", "-loglevel", "error", "-y", *inputs, "-filter_complex", ";".join(fc),
           "-map", "[v]", "-map", "[aud]", "-t", f"{total:.2f}", "-c:v", "libx264", "-crf", "20",
           "-preset", "slow", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k",
           "-movflags", "+faststart", OUT]
    subprocess.run(cmd, check=True)
    print("done", round(total, 2))


main()
