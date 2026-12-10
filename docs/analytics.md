# Analytics: what we log and how to read it

GA4 property `quotely-f7828` (p467635932). All the parameters below are registered in
Admin → Data display → Custom definitions (29 dimensions, 18 metrics, set up on 2026-11-24).
Custom definitions only apply from the day they were created, so earlier data won't have them.

Release 3.5.2 changed three things at once. Compare cohorts by `first_run_flow`
(`content_first` vs `legacy`) and by app version, not by date alone.

## The questions and where to find the answers

| Question | Where to look | Baseline before 3.5.2 (28 days to 2026-11-23) |
|---|---|---|
| Do new users stay? | Retention → cohort, split by user property **First run flow** | Week 1: 23%, week 4: ~5% |
| Do new users see content quickly? | Event `first_content_shown`: metric **Ms since launch**, dimension **Source** (network/cache/seed) | new |
| How much do they do on day 0? | Event `day0_actions`, last event per user: **Day 0 total**, saves, shares | new (Snake Classic: 4–6 actions on day 0 meant 3x the D1 of 1 action) |
| Which setup cards work? | `onboarding_card_shown` vs `onboarding_card_action`, by **Card** and **Action** | old pages: 88 of 487 first opens reached the widget step |
| Are notifications opened? | `notif_open` by **Notification kind** and **Notification origin**, against `notification_receive` (pushes) and `notification_scheduled` (local) | 160 opens / 11,889 received (1.3%) |
| Are people backing off? | `notifications_backoff_applied`, `notifications_calm_migrated`, user property **Notification profile** | new |
| Uninstalls | `app_remove` vs `first_open` | 245 / 487 |
| Review requests | `review_prompt_eligible`, `review_requested` by **Trigger**; then ratings in Play Console | 4 ratings in total |

Play Console → Grow users shows installs from Play search: 30.4K impressions → 1.7K listing visitors → 438 installs (27% of visitors install).

## Events added in 3.5.2

**First run**
- `first_content_shown`: `ms_since_launch`, `source`.
- `onboarding_card_shown`: `card`, `day`, `step` (starter cards only).
- `onboarding_card_action`: `card`, `action` (accept/dismiss/later), `day`.
- `day0_actions`: `saves`, `shares`, `scenes_viewed`, `facts_answered`, `items_viewed`, `total`, `session`. Counts are running totals, so use the user's highest `session`.
- User property `first_run_flow`.

**Notifications**
- `notification_scheduled`: `kind`, `minutes`, `count`, `first_source`.
- `notif_open`: `kind`, `origin` (local/push), `state`, `source`. Firebase reserves the name `notification_open` and logs it itself for pushes only.
- `notifications_calm_migrated`: `kinds_off`, `kinds_on`.
- `notifications_backoff_applied`: `ignored`, `kinds_off`.
- `notifications_backoff_restored`: `kinds_on`.
- `notification_time_changed`: `kind`, `minutes`, `previous`.
- User property `notif_profile` (calm/full/backoff/off).
- `kind` values: qotd_local, qotd_push, inspiration, fact, brain_food, scene, followed_author, followed_title, weekly_motivation_monday, weekly_weird_fact, weekly_friday_lines, weekly_unsung_legends (3.6.0), broadcast, other.

**Reviews**
- `review_prompt_eligible`: `active_days`, `days_since_install`. Logged once per install, so expect a spike after the release from existing users.
- `review_requested`: `trigger` (save/share/fact_correct), `active_days`, `times_asked`. The OS may still show nothing.
- `review_store_page_opened`: `source` (settings/support).
- Removed: `review_prompt_shown`, `review_prompt_answer`.

## Events added for Unsung Legends (weekly series, 3.6.0)

Every event carries `series` (the series key, `unsung-legends` first) so later weekly
series report the same way. Entry ids are never sent.
- `series_card_shown`: `series`, `card` (story/quote), `day` (0 = Monday … 6). Once per card per entry per app run.
- `series_card_opened`: `series`, `card`. The Today card was tapped through to the entry.
- `series_entry_viewed`: `series`, `source` (today_story/today_quote/push/past/author/link), `live` (true/false).
- `series_story_read`: `series`, `live`. The end of the story scrolled into view.
- `series_past_opened`: `series`, `source` (entry/past_messages/link).
- `series_source_opened`: `series`. The Wikipedia link.
- `series_author_action`: `series`, `action` (follow/unfollow/more).
- `content_shared` gains `kind` = `series_entry` (format text).
- `notif_open` gains `kind` = `weekly_unsung_legends` (topic `unsung-legends`, route `/unsung-legends`).
- Screen views: `series_entry`, `series_entry_by_id`, `series_past`.
- Register on release day: dimensions **Series** (`series`) and **Live** (`live`). `card`, `action`, `day`, `source` and `kind` are already registered.

## Adding a new parameter

Register it in GA4 Custom definitions the same day you ship it:
- text values → dimension;
- numbers → metric, with unit Standard, or Milliseconds for times;
- user properties → user-scoped dimension.

Don't register IDs or free text: too many unique values makes reports show "(other)".
Limits are 50 event dimensions, 25 user dimensions and 50 metrics.
