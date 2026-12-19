# Quotely · Reading Room · review of 19 December 2026

Merged to `master` as 4.0.0. The text below was written before that. Everything is uncommitted and waits for the
owner's review. Commit messages must not name assistants or co-authors.

Approved references: `reading-room.html` (the design) and
`Quotely-Landscapes.html` (the illustrated headers). Later files win.

## State

- `flutter analyze`: no errors, 5 older warnings. `flutter test`: 533 pass.
- Reviewed on a Galaxy A24 and a Tab A9 against the live backend, in light and
  dark, with the tablet in both orientations. Screenshots are in the review
  folder of `Quotely-Reading-Room-Final.zip`.
- iOS has not been compiled. See `ios-mac-session/alpine.md`.

## Fixed in this review

- New open-book logo, icons and a native sunrise launch on Android and iOS.
- Landscape headers finished: strips fade at the sides on wide screens and stay
  at 1.3x text.
- Fast swiping on Today could throw "Duplicate keys found". Five crossfades
  now use `fadeSwap`, with a test.
- Turning the screen in the middle of a swipe threw a build error. Long lines on
  short landscape screens lost their caption; they now step down a size.
- Large text: the followed-people row overflowed, fact categories touched
  "True or false?", and the Legends card cut lines in half.
- The offline library's daily sync never ran again after the first download.
- Feedback sheet buttons were hidden by the keyboard. Share card tagline was cut.
- Rows of posters and chips fade at the edge on tablets instead of being chopped.
- Cards in search, past messages, series pages and the archive now share one look.

## Not verified

- Anything on iOS.
- Android 11 and older launch path (no such device or emulator here).
- A real purchase or restore.
- The consent flow on a real fresh install: onboarding was rendered in tests,
  because clearing the owner's app data was not allowed.
- A received push notification with the new icon.

## For the owner to decide

- The server caps the offline library at 5,000 quotes and 500 authors.
- The Support page says "No ads and no tracking", but the app uses Firebase
  Analytics.
- Old setup cards (`onboarding_card_slot.dart`, `starter_path_card.dart`,
  `starter_path.dart`) are no longer shown but still in the code.
