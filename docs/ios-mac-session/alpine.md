# Mac handoff: Reading Room, landscape headers and the new launch

19 December 2026. Branch `design/quotely-concepts`, based on
`76a182ab18a68a5cd75634be87546014dd28de60`. Nothing is committed yet.

**The Swift here was written on Windows and has never been compiled or run.**
Treat every iOS item below as unverified until you have seen it on a device.

## Get the code

If the branch already has `ios/Runner/LaunchScene.swift` and
`lib/components/thread/chapter_heading.dart`, the changes are in. Otherwise use
`Quotely-Reading-Room-Final.zip`. Earlier ZIPs are kept for reference only.

```sh
git switch -c design/quotely-concepts-mac 76a182ab18a68a5cd75634be87546014dd28de60
git apply --check /path/to/reading-room.patch
git apply --binary /path/to/reading-room.patch
flutter pub get
dart run build_runner build
flutter analyze
flutter test
flutter build ios --simulator --debug
```

Use the Mac's own `.env` and signing. Generated Riverpod and Drift files are
git-ignored, so `build_runner` is required.

## 1. Launch (test first)

- `LaunchScreen.storyboard` shows the still open-book logo. `Main.storyboard`
  loads `QuotelyViewController` (in `LaunchScene.swift`), which covers Flutter
  with the same picture, waits for the first frame, plays the sunrise and fades.
- `LaunchScene.swift` was added to `project.pbxproj` by hand. If Xcode cannot
  find the class, check it is in the Runner target's Compile Sources.
- `setFlutterViewDidRenderCallback` starts the scene. Confirm that plugins and
  widget links still work, because the controller is now a subclass.
- Cold start on an iPhone and an iPad, portrait and landscape, light and dark,
  outside the debugger. The logo must not jump, resize or change colour when the
  scene takes over. Look for a white flash, a second logo or a stuck cover.
- Reduce Motion: a short fade only. Warm resume: no launch scene.
- In-app theme opposite to the system: the launch follows the system, then the
  app opens in the saved theme.
- Compare with the Android recordings: both platforms draw the same scene.

## 2. Icons and widgets

- Home screen icon in light, dark and tinted. Notification and Settings sizes.
- Widget colours changed in `QuotelyWidgetShared.swift`: page `#FAF6F0` /
  `#171623`, accent `#A33D39` / `#FFB39C`, Newsreader for quotes. See `widget.md`.

## 3. The app

- Landscape headers on Scenes, Saved, People and Facts: coast, forest, village
  and observatory. Screens with less than 680 pt of usable height show the small
  picture instead. On an iPad in landscape the strip fades at both sides.
- Dynamic Type: at the first large sizes the strip stays; above that it goes.
  Nothing should overflow. Check Legends, the People avatar row and fact cards.
- Rotate during a swipe, a search and an open sheet. Feedback sheet: Cancel and
  Send stay above the keyboard in both orientations.
- VoiceOver reads the quote, then the author, then the actions.
- Support and restore with StoreKit testing only.

Record pass or fail, device, OS and theme in this file.
