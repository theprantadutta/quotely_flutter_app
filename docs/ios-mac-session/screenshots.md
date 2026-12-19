# iPhone and iPad store screenshots (Mac only)

The Android set is done. This is the matching App Store set. You take six app
screenshots on an iPhone and the same six on an iPad, then one command puts
them in the finished design. Do not redraw the design or reuse Android shots:
the App Store needs real iPhone and iPad screens.

`play_store_screenshots/` shows how the result should look.

## 1. Before you start

- Finish the Reading Room work in `alpine.md` first and check the app runs.
- Install Google Chrome and Pillow (`python3 -m pip install pillow`).
- Open Apple's "Screenshot specifications" page in App Store Connect Help and
  check that the sizes below are still accepted. They were not rechecked when
  these notes were written. If they changed, edit `SETS` in
  `tools/store/render.py`.

| Device | Simulator | Screenshot | Input folder |
|---|---|---|---|
| iPhone 6.9" | iPhone 17 Pro Max | 1320 x 2868 | `ios_screenshots/` |
| iPad 13" | iPad Pro 13-inch | 2064 x 2752, portrait | `ipad_screenshots/` |

## 2. Start the simulators

```sh
xcrun simctl list devices available     # find the names and UDIDs
IPHONE=<udid>; IPAD=<udid>
xcrun simctl boot $IPHONE; xcrun simctl boot $IPAD; open -a Simulator

for D in $IPHONE $IPAD; do
  xcrun simctl status_bar $D override --time 9:41 --dataNetwork wifi \
    --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 \
    --batteryState charged --batteryLevel 100
  xcrun simctl ui $D appearance light
done
```

Run the app with the real content, one simulator at a time:

```sh
flutter run --debug --dart-define=PROD_API=true -d $IPHONE
```

Finish onboarding, let the feeds load, and leave Settings > Appearance on
System with the default text size, accent and reading font. Keep the iPad
upright. Close any tips or permission messages.

## 3. Take these six, with these exact names

**Light mode only.** The owner does not want dark screenshots.

| File | Screen | What to show |
|---|---|---|
| `for_you_light.png` | Today tab > For you | A short quote, three lines at most |
| `scenes_light.png` | Scenes > Watch | A short famous line, poster loaded |
| `legends_light.png` | Today tab > Today, swipe to Unsung Legends | Whole card, portrait loaded |
| `facts_light.png` | Facts > Play | An unanswered card |
| `saved_light.png` | Saved | Five or six saved lines |
| `browse_light.png` | Scenes > Browse | Top of the page, all posters loaded |

Choosing content:

- Swipe For you until a warm, well-known line turns up. Android used Nicholas
  Winton on the phone and Fred Rogers on the tablet.
- No politicians, religion, violence, spoilers or sad lines. Skip the quote of
  the day if it is a gloomy one.
- Heart good lines as you go, so Saved is full. Check every one of them.
- Wait for pictures to load and for movement to stop before each shot.

```sh
shot() { xcrun simctl io "$1" screenshot --type=png "$2"; }

shot $IPHONE ios_screenshots/for_you_light.png
```

Repeat for the other screens, then do the same on the iPad into
`ipad_screenshots/`. Use `simctl`, not a Mac screen capture, which gives the
wrong size. Check the sizes:

```sh
sips -g pixelWidth -g pixelHeight ios_screenshots/*_light.png ipad_screenshots/*_light.png
```

## 4. Make the store images

```sh
python3 tools/store/render.py iphone ipad
```

This replaces:

- `ios_app_store_screenshots/quotely-ios-01..06.png`
- `ipad_app_store_screenshots/quotely-ipad-01..06.png`
- `quotely-appstore-header-3840x1646.png`
- `quotely-appstore-search-result-3840x2560.png`

The words are in `FRAMES` in `render.py`, shared with Android. The design is in
`art.html`. The iPhone and iPad layouts have never been run with real captures,
so look at every image at full size: text clear of the device, nothing cut
off, no seam where two images meet, the notch area tidy. Adjust `art.html` if
needed, then run `render.py play play-tablet` too and check Android still looks
right (those need no new screenshots).

## 5. Finish

- Delete the old files: numbered `01_` to `10_` in both input folders, and
  `-07` and `-08` in both output folders.
- `xcrun simctl status_bar $D clear` for both simulators, and stop `flutter run`.
- Show the owner the images. Upload to App Store Connect, commit or push only
  when they say so.
