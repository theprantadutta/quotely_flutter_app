# Quotely brand files

The logo is an open book with the sun rising out of it: ink pages and a coral
sun by day, cream pages and a moon by night. It is drawn on a 100-unit square:

| Part | Shape | Day | Night |
| --- | --- | --- | --- |
| Sun or moon | centre 50,38, radius 17 | `#ED6143` | `#FFE9C7` |
| Left page | `M50,47 C42,38 27,36 14,41 V73 C27,68 42,70 50,79 Z` | `#272034` | `#FCF5EC` |
| Right page | the left page mirrored at x = 50 | `#52364C` | `#958E9D` |
| Spine | 1.6 wide, page colour | `#FAF6F0` | `#171623` |

Run `python tools/compose_brand_assets.py` (needs Pillow) from the Flutter
project root. It rebuilds every logo, launcher, notification, launch and store
image in both native projects. Only `app/` is bundled into the Flutter app. The
iOS dark and tinted icons are a transparent mark; the Android notification icon
is a white silhouette. Adaptive icons keep the mark in the middle 66 of 108 dp.

The same shapes are written out in four places. Change them together:
`tools/compose_brand_assets.py`, `android/app/src/main/res/drawable/launch_mark.xml`,
`android/.../LaunchScene.kt` and `ios/Runner/LaunchScene.swift`.

## Launch

The system shows the still logo. When Flutter draws its first frame the sun
rises over the lake (about 0.76 s) and the scene fades into the app (0.26 s).
With animations off, the logo only fades. Android runs this from
`MainActivity.kt` and `LaunchScene.kt`; iOS from `QuotelyViewController` in
`LaunchScene.swift`, which `Main.storyboard` loads. The splash plugin is gone;
do not run a splash generator over these files.
