# Promo video tools

These scripts built `../quotely-promo-landscape.mp4` (1920x1080, light mode, for Play and YouTube). The thumbnail is `assets/brand/store/quotely-video-thumbnail-1280x720.png` (from `tools/store/render.py`). The valley behind the phone comes from `tools/store/art.html`, drawn by headless Chrome. Adapted from snake_classic's `store_listings/play-store-video`.

## 1. Record (Galaxy A24, 1080x2340)

- Other sessions share the A24. Ask them first and check `adb shell pgrep screenrecord`. Never restart adb.
- Switch the phone to light mode with `adb shell cmd uimode night no`, and restore it afterwards.
- Back up the app's data first, save a few lines for the Saved clip, and restore the data afterwards.
- Hide Samsung's edge handle with `settings put secure edge_enable 0`, and set it back to 1.
- Check the quote on screen, including the one dimmed behind the Ask sheet: no politics, alcohol or violence.
- Record one clip per scene with `screenrecord --bit-rate 12000000 --time-limit 40 /sdcard/q_rec.mp4` and stop it with `pkill -INT screenrecord`.
- In Git Bash, set `MSYS_NO_PATHCONV=1` before `adb pull /sdcard/...`.
- `screenrecord` stops writing while the screen is still, so a clip can be shorter than the take. The renderer holds the last frame.
- Raw clips (`rec*.mp4`) are git-ignored. Pick the cuts from a contact sheet (`ffmpeg -vf fps=1`).

## 2. Render

```
FF=<python>/site-packages/imageio_ffmpeg/binaries/ffmpeg-win-x86_64-v7.1.exe
python render_landscape.py $FF scenes.json music.mp3 ../quotely-promo-landscape.mp4
```

`scenes.json` lists each segment: `src`, `a`/`b` trim in seconds, then `chip`/`title`/`sub` for the caption. Keep the mp4 under 10 MB.

## Music

"Gymnopedie No 1" by Kevin MacLeod (incompetech.com), licensed under Creative Commons: By Attribution 4.0 (https://creativecommons.org/licenses/by/4.0/).

Download it from https://incompetech.com/music/royalty-free/mp3-royaltyfree/Gymnopedie%20No%201.mp3 as `music.mp3`; the file is git-ignored. **The credit above must appear in the YouTube description.**

## 3. Publish

YouTube can't replace the file of an existing video: upload a new one and change the link in Play.

- Current video (4.0.0, public since 2026-12-19): https://www.youtube.com/watch?v=RYIetxKeLL4
- Upload to YouTube (public or unlisted, ads off) with the music credit in the description.
- Put the `youtube.com/watch?v=` URL in Play Console > Main store listing > Video.
