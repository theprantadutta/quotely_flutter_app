# Unsung Legends — plan

Each week Quotely celebrates one person whose brilliance was doubted, ignored
or punished in their lifetime and who is celebrated now (Van Gogh, Emily
Dickinson, Alan Turing, Ada Lovelace, Kafka, Rosalind Franklin...). Authors
preferred, but anyone qualifies. First week: **Monday 14 December 2026**.

Decisions so far (Dec 10):

| Question | Decision |
| --- | --- |
| Name | Unsung Legends |
| A week | Monday: the story. Every day: one of their quotes on Today. Page with both, linked to the author page. |
| Who | Anyone. If a person lacks quotes (or an Author row), backend AI jobs add them. |
| Curation | Fully automatic. Prompts grounded in sources so only authentic material gets through; users flag anything wrong with the existing report flow. |
| Tone | Respect first. Celebrate the work, not the tragedy. |
| Future | More weekly features will follow, so this is built as the first of a reusable "series". |

## Built for more features: series

Instead of one-off tables, endpoints and screens (the Motivation Monday
pattern repeated per feature), add one generic layer:

- **`Series`** (backend config, not a table at first): key (`unsung-legends`),
  title, eyebrow, cadence (weekly, starts Monday), FCM topic, route, prompt
  set, min quotes per entry.
- **`SeriesEntry`** table: one row per week per series. Id, SeriesKey,
  WeekStart (DateOnly, a Monday), Status (`queued | live | past | rejected |
  pulled`), subject (`AuthorSlug`, nullable for non-person series later),
  Headline, Story, ThenLine ("Sold one painting in his lifetime"), NowLine
  ("Among the most valued artists in history"), Born/Died years, Field,
  SourceUrl + SourceRevisionId (Wikipedia), VerificationStatus + CheckNote,
  DateAdded/Modified.
- **`SeriesEntryQuote`**: EntryId, DayIndex 0-6, QuoteId (the week's seven
  quotes, picked once so every device sees the same).
- **Endpoints** (generic, keyed by series): `GET Series/GetCurrent?series=`
  (entry + story + 7 quotes) and `GET Series/GetAll?series=&page=` (past
  weeks).
- **App**: one `SeriesEntryScreen`, one `SeriesTodayCard`, one past-list
  `PastKind.series(key)`, one `NotificationType` per series. A new weekly
  feature later = a new series key + prompts + copy, no new plumbing.

## Backend jobs (all automatic)

1. **SeriesCandidatesJob** (weekly, Wed): keeps the Unsung Legends queue at
   least 4 weeks ahead.
   - AI proposes candidates against a strict brief: clearly overlooked,
     doubted or persecuted in life, widely recognised now; spread across
     fields, eras, regions and genders; no repeat within 52 weeks.
   - Each candidate must resolve to a real Wikipedia article (verified like
     `VerifyWikipediaUrlAsync`), else dropped.
   - Ensures an `Author` row (reuse the per-person path of
     `GenerateAiAuthorDetailJob`) and at least 7 genuine quotes: Wikiquote
     first (`WikiquoteAuthorImportJob` for that person), then AI quotes that
     must pass the existing attribution check (`AttributionCheck`). Never
     filled with invented quotes; if 7 can't be reached, the person waits.
2. **SeriesStoryJob** (runs after 1): writes the story **only from the fetched
   Wikipedia article text** (passed in the prompt, revision id stored).
   - Writer prompt: use only facts present in the source; no invented
     dialogue, no quotes in the story itself, no speculation about feelings;
     150-220 words; structure then / turning point / now.
   - Respect rules: no sensationalising illness, suicide or persecution;
     state hard facts plainly (e.g. Turing's prosecution and the 2013
     pardon) and keep the focus on the work and its legacy; no
     "tragic genius" clichés; present-day framing of identity.
   - **Verifier pass** (a second model call, like `FactCheck`): every claim is
     checked against the same source text; any unsupported claim → rewrite
     once, then reject and move to the next candidate. Verdict and note
     stored on the entry. Note: no model can promise 100% accuracy; grounding
     in the source plus an independent check is the strongest automatic
     guarantee, and user flags catch the rest.
3. **SeriesPublishJob** (Monday 06:00 UTC): promotes the next verified
   `queued` entry to `live`, marks last week `past`, picks the 7 quotes,
   pushes FCM topic `unsung-legends` (route `/unsung-legends`).
   - Cadence: Monday already pushes Motivation Monday and Daily Inspiration.
     Move Daily Inspiration's Monday push off (it keeps Wed/Fri) so Monday
     stays at two pushes. Add the topic's analytics kind in
     `NotificationCadence`.
4. **Flags**: extend `UserReport.ContentType` with `series_entry`. N
   (start: 3) open flags on a live entry → status `pulled`, it disappears
   from the app, the admin dashboard shows it for review.

## App

- **Today**: Monday, an "Unsung Legends" story card (photo, name, years,
  then/now lines, "Read their story"). Tuesday-Sunday, a "This week's
  legend" card with that day's quote. Position: right after Quote of the day.
- **Legend page** (`SeriesEntryScreen`): `BigNameHeader`, then/now lines,
  the story, the week's quotes, Follow, "More from <name>" → author page,
  source link (Wikipedia), Report button.
- **Past legends** list from the past-messages screen.
- **Settings**: Unsung Legends notification toggle, on by default for new
  installs; existing users subscribed on update.
- Later: a widget variant, share card for the story.

## Admin dashboard

A Series page: the queue (next 4+ weeks), live, past, pulled; buttons to
skip, pull, re-run story, publish now. Automatic by default, this is the
emergency brake.

## Timeline to Monday 14 Dec

- Thu-Fri: backend (tables, jobs, endpoints, tests), run candidate + story
  jobs so weeks 1-4 are queued and checked.
- Fri-Sat: app (card, page, past list, notifications), release 3.6.0
  submitted Saturday at the latest so review clears by Monday.
- If the app isn't approved by Monday, the backend still publishes; the card
  appears as soon as users update.

## Unsung Legends (app)

Built Dec 10 in the Flutter app as a generic weekly **series** layer; Unsung
Legends is its first series. Not yet tried against the real backend (mocked
in tests).

- **Registry** `lib/constants/series.dart`: `SeriesDef` per series (key,
  title, Today eyebrows, button copy, past-list title and chip, empty copy,
  author-page chip, push route, `notif_open` kind, `NotificationType`, share
  template, report reasons). `kSeries`, `kSeriesNotificationTypes`,
  `kSeriesDefaultOnPrefKeys`, `seriesByKey/ByTopic/ByPushRoute`.
- **A new series** = one more `SeriesDef` + its `NotificationType` in that
  file (added to the three lists). Screens, providers, the service, routes,
  push routing, settings, past list and reports pick it up.
- **Data** `lib/dtos/series_entry_dto.dart` (`SeriesEntry`, `SeriesSubject`,
  `SeriesDayQuote`, `SeriesPage`; hand-parsed, tolerant of nulls, bad quotes
  dropped, `quoteForDay` falls back to the nearest earlier day, else any).
  `lib/services/series_service.dart` (`getCurrent`/`getAll`/`getById`, 404 →
  null; current entry network first with a saved copy used offline within its
  own week). URLs in `lib/constants/urls.dart`.
- **Providers** `lib/riverpods/series_providers.dart`:
  `currentSeriesEntryProvider(key)` (keepAlive), `seriesEntryByIdProvider`,
  `seriesPageProvider`, `seriesStoriesReadProvider` (stories opened).
- **Today** `lib/screens/tab_screens/home_screen.dart` (`_seriesSpot`), right
  after Quote of the day: story card on Monday and until the story is opened,
  then that day's quote; hidden on 404/error.
  `lib/components/series/series_today_card.dart`.
- **Entry screen** `lib/screens/series_entry_screen.dart`: `BigNameHeader`,
  Follow + "More from" (with an author slug), headline, then/now, story,
  the week's quotes so far (today outlined), Source: Wikipedia, Past legends,
  Report (`series_entry`), text share.
- **Past legends** `lib/screens/series_past_screen.dart` +
  `lib/components/series/series_past_list.dart`; also a "Legends" chip in
  Past messages. Routes `/series/:key`, `/series/:key/entry/:id`,
  `/series/:key/past` (`lib/navigation/routes.dart`, `app_navigation.dart`).
- **Notifications**: a "Stories" group in Settings with the Unsung Legends
  toggle; on by default for new installs (`calmDefaultOn`) and for updated
  installs without a stored value; topic `unsung-legends`. Push
  `routeName` `/unsung-legends` redirects to the current entry (cold start
  too); `notif_open` kind `weekly_unsung_legends`.
- **Reports**: `ReportTarget.seriesEntry` in
  `lib/components/thread/report_sheet.dart` (`contentType: series_entry`).
- **Author page**: "Featured in Unsung Legends" link while the author is the
  live subject.
- **Analytics**: `lib/services/series_events.dart`, listed in
  `docs/analytics.md`.
- **Tests**: `test/series_test.dart`, `test/series_widgets_test.dart`
  (fixtures in `test/series_fixtures.dart`), plus a `series_entry` flag in
  `test/feedback_sheets_test.dart`.
