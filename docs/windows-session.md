# Notes for the next Windows session

This is what the Mac session did between **8 and 11 December
2026**, what state everything is in, and what is still to do. The feature
plan is in [unsung-legends-plan.md](unsung-legends-plan.md); the iOS-only
history is in [ios-mac-session.md](ios-mac-session.md).

## 19 December 2026 (Mac): iOS 4.0.1 submitted, whole database audited

**Read this first; the older notes follow.** Details of the iOS release are in
[ios-mac-session.md](ios-mac-session.md). The audit is explained in the backend
`README.md`, section "Content audit".

**Why.** For you served an antisemitic line by Bashar al-Assad. The owner does not
want dictators, terrorists or hateful lines in Quotely. Every quote, fact, author
bio, scene line, title, story and cached search was read in full, then each flagged
quote and fact was checked again before anything changed.

**Already live in the production database**

- 13 people deleted with their 122 quotes: Bashar al-Assad, Abu Bakr al-Baghdadi,
  Adolf Eichmann, Saddam Hussein, Muammar Gaddafi, Kim Il-sung, Kim Jong-il,
  Kim Jong-un, Augusto Pinochet, Francisco Franco, Enver Hoxha, Slobodan Milosevic,
  Leopold II of Belgium.
- 10 more people deleted on the owner's decision, with 86 quotes: Mao Zedong, Vladimir
  Lenin, Ruhollah Khomeini, Robert Mugabe, Al Capone, Marquis de Sade, Roman Polanski,
  Cecil Rhodes, William Shockley, Sung Jae-gi.
- 8 more deleted on the owner's decision, with 63 quotes and, as the owner asked, no
  backup: Ali Khamenei, Ebrahim Raisi, Suharto, Islam Karimov, Philippe Pétain, Erich
  Honecker, Vyacheslav Molotov, António de Oliveira Salazar.
- All 75 invented authors (Captain Thaddeus Brinehart, Dr. Elara Voss...) deleted with
  486 quotes, plus 63 old daily-pick rows that pointed at deleted quotes. The two
  monthly jobs that made them up are removed from the code. Never add them back.
- The audit hid 1,107 quotes and 6 facts instead of deleting them; 1,025 of those
  quotes remain after the deletions above. 11,517 quotes and 1,484 facts stay visible.
- Seven author names, taglines or bios corrected; author and tag counts redone.
- The CSV backups (all but the 8 above) are only on the Mac, in `Quotely/backups/` next to the two repos.

**To do next**

| # | Step | Who |
| --- | --- | --- |
| 1 | **Done**, checked 25 December: the live retractions list all 757 deleted quotes. Before the deploy: Until then the blocked list, the import filter, the "unsuitable" check and the People list fix are not running, the daily 04:45 UTC import is unfiltered, and phones that already downloaded a deleted quote keep it. **Deploy before 1 January 03:30 UTC**, when the old code would invent new authors again. No migration. | Owner |
| 2 | **Done** 25 December: read all 102 people and about 730 quotes added since; 46 quotes and 1 fact hidden (backend README, "Content audit"). Qasem Soleimani is hidden and blocked, not deleted. | Windows or Mac |
| 3 | Ship 4.0.2 (36): the `lib/services/retractions.dart` change (a saved quote we removed now says so) and the paged author sync that drops deleted people from phones. iOS was submitted on 25 December, see `ios-mac-session.md`. Android 4.0.2 (36) was sent for review on 25 December with a full rollout, after a check on the A24 and Tab A9 (saved Poster and Glow move to Alpine). Older versions say "couldn't confirm ... said this". | Windows or Mac |

**Waiting for the owner's decision**

- Political leaders still in the app, their worst lines hidden: Mohammad
  Reza Pahlavi, Marcos, Putin, Lukashenka, Maduro, Netanyahu, Modi and others. Also Sheikh Hasina and Sheikh Mujibur Rahman, whose flagged lines
  were left visible on purpose.
- 21 scene lines a careful reader might object to, and 15 in untranslated French or
  Japanese. Scene lines have no "hidden" state, so these were not touched.

**Known gaps**

- 18 authors have no visible quotes left, mostly because every line was untranslated
  (Virgil, Ovid, Molière, La Rochefoucauld, Camões, Sor Juana, Lucretius...). They
  deserve English translations.
- Duplicate authors to merge: Lao Tzu and Laozi, the two T. S. Eliots, the two
  Tolkiens, the two Hegels.
- Cut-off bios: Al Pacino, Ambrose Bierce, Coco Chanel, George Marshall, Isaac
  Bashevis Singer, John Quincy Adams, Margaret Atwood, Martin Scorsese. Jane Goodall,
  Jimmy Carter and Ratan Tata are described as living.
- Many lines under famous names sound invented or misattributed. The audit did not
  check sources, only what the lines say.

## To do next (in this order)

| # | Step | Who | Status |
| --- | --- | --- | --- |
| 1 | Apply migration `AddSeries` to production (`dotnet ef database update` in `quotely-dotnet-api`). Additive: two new tables, nothing else changes. | Mac | **Done** 2026-12-11 (tables exist, empty) |
| 2 | Deploy the backend at `1eebd2d` or later (and the dashboard, if deployed separately). | You | **Done** (job server restarted 2026-12-10 18:24 UTC; series jobs registered) |
| 3 | Admin dashboard → **Series** → **Run candidates**. It picks 4 legends, makes sure each has 7+ verified quotes, writes and checks the stories (it enqueues the story job). Read them on the Queue tab. **Must happen before Monday 14 Dec 05:30 UTC**, or nothing goes live that Monday (publish keeps the app empty rather than inventing a week). | You | **Done** 2026-12-11: queued Zora Neale Hurston (14 Dec) and Ida B. Wells (21 Dec); Fernando Pessoa and Averroes rejected by the check |
| 4 | Monday 05:30 UTC: `SeriesPublishJob-unsung-legends` publishes the first week and pushes topic `unsung-legends`. Check the Live tab and the app afterwards. | Automatic | — |
| 5 | Register the two new GA4 custom dimensions `series` and `live` (see `docs/analytics.md`). | You | **Done** 2026-12-11 |
| 6 | Android: build and test 3.6.0 (33) on a device, then release. The iOS IPA for 3.6.0 (33) was built on the Mac; uploading and submitting it is the usual Transporter + App Store Connect routine. | You | **AAB built** 2026-12-11 on Windows. Checked in debug against prod on the A24 and Tab A9: Stories notification group, empty Legends tab, first run. The Today card and story screen need a live entry: check after Mon 14 Dec 05:30 UTC. On Windows, run `dart run build_runner build` after pulling (generated files are gitignored). |

## Unsung Legends (new, 3.6.0)

Each week one person who was doubted, ignored or punished in their lifetime
and is celebrated now. Monday: a short story ("doubted then, celebrated
now"). Every day: one of their quotes on Today. Built as the first of a
reusable **weekly series**, so a future weekly feature is a new key + prompts
+ copy, not new tables, endpoints or screens.

**Backend** (`quotely-dotnet-api`, README sections "Unsung Legends (weekly
series): API and flags", "…: jobs" and "Unsung Legends: admin"):

- Tables `SeriesEntries` / `SeriesEntryQuotes` (`Entities/SeriesEntry.cs`,
  migration `AddSeries`). `SeriesCatalog` holds the series settings.
- Statuses: `draft → queued → live → past`, or `rejected` / `pulled`.
- Jobs (UTC): `SeriesCandidatesJob` Wed 05:00, `SeriesStoryJob` daily 06:00
  (no AI calls when there are no drafts), `SeriesPublishJob` Mon 05:30.
- Authenticity: candidates must be dead, have a real Wikipedia article and
  7+ verified-genuine quotes (existing quotes → Wikiquote → AI author path
  with the attribution check; never padded). The story is written **only from
  the fetched Wikipedia article** (revision id stored), then a separate
  verifier call checks every claim against the same text and the job confirms
  each cited sentence is really in the article. One rewrite, then rejected.
  No model can promise 100%; user flags catch the rest.
- Flags: `contentType: "series_entry"`. 3 open flags pull a live/past week
  automatically; "delete" on the reports page pulls instead of deleting.
- Public API: `GET Series/GetCurrent|GetAll|GetById?seriesKey=unsung-legends`.
- Admin: `api/v1/admin/series/...` + dashboard page **Series** (queue tabs,
  entry sheet, Reject / Pull / Restore / Requeue story / Run candidates /
  Publish now).
- Cadence: Daily Inspiration no longer pushes on Mondays (Wed/Fri only), so
  Monday stays at two pushes. Topic kind `weekly_unsung_legends`.

**App** (`quotely_flutter_app`): registry `lib/constants/series.dart`; Today
card after Quote of the day (story until opened, then the day's quote);
`SeriesEntryScreen`; Past legends list; "Stories" notification group (on by
default for new installs and for updated installs with no stored choice);
push route `/unsung-legends`; report sheet supports `series_entry`. The
new-install primer now says "Start with one a day, plus a weekly story."

## How it was tested on the Mac (nothing touched production)

- Backend unit tests: **599 pass** (357 before). App: **503 pass** (456
  before), analyzer at the existing 5 issues. Dashboard `npm run build` clean.
- End to end against a **throwaway Postgres** (Homebrew postgresql@17 on port
  55432, deleted afterwards): all migrations applied, Authors / Quotes / Tags
  copied read-only from production, then the real jobs run in an in-process
  harness with **real AI and Wikipedia** and a **fake push client**:
  - Candidates picked Emily Dickinson, Zora Neale Hurston, José Rizal and Sor
    Juana Inés de la Cruz (skipped Semmelweis and Galois: under 7 verified
    quotes). All four stories passed the check first time (26–30 claims each,
    all supported) and read well and respectfully.
  - Publish promoted Dickinson, picked 7 distinct poems, "sent" the push.
  - API answered 200 / 400 as designed; 3 flags pulled the week (404 after).
  - The app ran in the iOS simulator against that local API: Today card,
    story screen, week's quotes, Past legends all render correctly.
- Bug found by the end-to-end run and fixed: the quote picker chose two
  wordings of one Van Gogh line; it now skips near-duplicates (same 0.6
  trigram rule as the dedup cleanup).
- None of the throwaway data exists in production: step 3 above generates
  the real queue.

## Other changes this session

- **Production data:** `Authors.QuoteCount` recounted for Franz Kafka (20 →
  24) and 111 other drifted authors (0 drifted now). Cause not investigated;
  some job adds quotes without recounting.
- **App Store Connect:** 3.5.4 (32) submitted 8 Dec, automatic release. Age
  rating answered (location sharing: No, dating: No; still 4+). Quotely
  **removed from sale in China mainland** (needs a CAC security assessment
  and AI-content filing, because Ask and author bios use AI); the other 174
  regions are unchanged.
- **Backend `.env` on the Mac:** `QUOTELY__AI__FREEWAY_BASE_URL` fixed to
  `https://freeway.pranta.dev` (it had the Docker-internal
  `http://freeway-api:8080` from the server). The `TESTING_CONNECTION_STRING`
  is the Windows PC's local Postgres; there is only one real database.

## Known gaps / worth a look

- Flags are not deduplicated per device (reports carry no user id), so one
  device sending 3 flags pulls a week. Restore it from the Series page.
- Days roll over at **UTC midnight**, like the other "of the day" content, so
  in Bangladesh the day's legend quote changes at 06:00 local.
- Author slugs: the AI author path keeps accents (`sor-juana-inés-de-la-cruz`,
  like the existing `beyoncé`), the Wikiquote path strips them. Pre-existing.
- Sharing a story is text only (no share-card image yet). No widget yet.
- Legend quotes are filtered for profanity and broken text, not for mood: a
  dark line (e.g. about death) can be one of the week's seven.
