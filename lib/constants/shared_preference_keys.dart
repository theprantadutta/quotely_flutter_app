const kThemeModeKey = 'theme_mode_key';
const kFontFamilyKey = 'font_family_key';
const kIsDarkModeKey = 'is_dark_mode_key';
const kFlexSchemeKey = 'is_flex_scheme_key';
const kBiometricKey = 'biometric_key';
const kIsGridViewKey = 'is-grid-view';

/// Legacy key from the retired painted view modes (book/deck/scroll/
/// coverflow); removed on startup now that Home & Facts use one carousel.
const kLegacyContentViewModeKey = 'content-view-mode';

/// Bump this whenever terms.md or privacy.md changes in a way that requires
/// users to re-accept. Users who accepted an older version will see the
/// consent dialog again on next launch.
/// History:
///   2 = original terms (stored under the legacy 'hasAcceptedTermsV2' bool)
///   3 = added AI-generated content disclosure to privacy policy (2026-06-05)
///   4 = in-app copies brought up to the published Privacy 2.0 and Terms 1.1:
///       Support Quotely purchases, AI content, reports, and the statement
///       that Quotely is not a political entity (2026-12-17)
const kCurrentLegalVersion = 4;
const kAcceptedLegalVersionKey = 'accepted-legal-version';

/// Legacy bool key from before legal versioning; migrated to
/// [kAcceptedLegalVersionKey] and removed on first read.
const kLegacyAcceptedTermsKey = 'hasAcceptedTermsV2';

/// One-time "swipe up for more" coach overlay on the Home/Facts carousel.
const kCarouselCoachShownKey = 'carousel-swipe-coach-shown';

/// The user's chosen interests (merged quote tags + fact categories). Used as
/// the base filter for the Home & Facts screens. Stored as a string list.
const kInterestsKey = 'user-interests';

/// Whether the user has completed the post-onboarding interest picker. Gates
/// entry to the app the same way onboarding does.
const kHasSelectedInterestsKey = 'has-selected-interests';

const kNotificationEnabled = 'notification-enabled';
const kNotificationMotivation = 'notification-motivation';
const kNotificationDailyInspiration = 'notification-daily-inspiration';
const kNotificationQuoteOfTheDay = 'notification-quote-of-the-week';
const kNotificationFactOfTheDay = 'notification-fact-of-the-day';
const kNotificationDailyBrainFood = 'notification-daily-brain-food';
const kNotificationWeirdFactWednesday = 'notification-weird-fact-wednesday';

/// Set once the notification-default prefs have been seeded + subscribed (see
/// [NotificationService.initializeNotificationPreferencesOnce]). Once true, the
/// Home startup job won't re-seed prefs and clobber the user's choices.
const kNotificationsInitializedKey = 'notifications_preferences_initialized';

/// Whether the user has been shown the post-interests notification permission +
/// preferences screen. Gates that screen the same way onboarding/interests do.
const kHasSeenNotificationPrompt = 'has-seen-notification-prompt';

/// Which defaults apply to notification prefs that have no stored value:
/// 'legacy' (every kind on, as before) or 'calm' (only Quote of the day).
/// Decided once per install; see [NotificationService.usesCalmDefaults].
const kNotificationDefaultsKey = 'notification-defaults';

/// Set by the router the first time onboarding is shown.
const kOnboardingShownKey = 'onboardingShown';

/// Set once the user has donated. The donation products are non-consumable, so
/// a user can only ever buy one; this hides the donation tiles afterwards so we
/// don't ask again. Restored from the store on open too, for reinstalls.
const kIsSupporterKey = 'is-supporter';

// --- Thread redesign -------------------------------------------------------

/// Appearance (replaces the flex-scheme / Google-font / grid prefs above,
/// which are migrated once and then removed; see AppearanceSettings.load).
const kAppearanceThemeKey = 'appearance-theme-mode';
const kAppearanceAccentKey = 'appearance-accent';
const kAppearanceQuoteScaleKey = 'appearance-quote-scale';
const kAppearanceReadingFontKey = 'appearance-reading-font';
const kAppearanceLayoutKey = 'appearance-layout';

/// Legacy on/off for the glow; read once to seed [kAppearanceBackdropKey].
const kAppearanceGlowKey = 'appearance-background-glow';
const kAppearanceBackdropKey = 'appearance-backdrop';

/// The last scene poster shown behind the app; the Poster background falls
/// back to it on a day with no scene (see backdrop_poster_provider.dart).
const kLastBackdropPosterKey = 'backdrop-last-poster-url';
const kAppearanceMigratedKey = 'appearance-migrated-v1';
const kSpotlightFontMigratedKey = 'appearance-spotlight-font-v1';
const kAlpineBackdropMigratedKey = 'appearance-alpine-backdrop-v1';

/// Interests → SCREEN picks (movie, tv, anime, game, cartoon). Kept apart from
/// [kInterestsKey] because those strings filter quote tags and fact
/// categories, and "Movies" is already a fact category.
const kScreenInterestsKey = 'screen-interests';

/// Scenes: spoiler shield (default on), followed title ids + slugs, and the
/// per-title "watched up to episode N" setting (JSON map titleId -> N).
const kSpoilerShieldKey = 'spoiler-shield-enabled';
const kFollowedTitlesKey = 'followed-title-ids';
const kFollowedTitleSlugsKey = 'followed-title-slugs';
const kWatchedUpToKey = 'watched-up-to-episode';

/// Authors the user follows (slugs). Powers the People stories and the
/// "From people you follow" strip, and each one's `author_<slug>` topic when
/// "People you follow" is on.
const kFollowedAuthorsKey = 'followed-author-slugs';

/// Recently opened people, newest first (JSON list of {kind,id,name,image}).
const kRecentPeopleKey = 'recent-people';

/// Daily activity log for the streak card: JSON map yyyy-MM-dd ->
/// {"q": quotesViewed, "s": scenesViewed, "f": factsViewed}.
const kActivityLogKey = 'activity-log';

/// Optional nickname; its initial fills the You avatar in the tab headers.
const kNicknameKey = 'user-nickname';

/// Notifications added by the redesign.
const kNotificationFridayNightLines = 'notification-friday-night-lines';
const kNotificationFollowedTitles = 'notification-followed-titles';

/// "People you follow": a push when an author you follow gets new quotes.
const kNotificationFollowedPeople = 'notification-followed-people';

/// Quiet hours, minutes after midnight. Foreground notifications that arrive
/// inside the window are not shown.
const kQuietHoursEnabledKey = 'quiet-hours-enabled';
const kQuietHoursStartKey = 'quiet-hours-start';
const kQuietHoursEndKey = 'quiet-hours-end';

/// Offline library: only download over Wi-Fi, and per-pack saved counts.
const kWifiOnlyKey = 'offline-wifi-only';
const kOfflinePackCountPrefix = 'offline-pack-count-';

/// Facts game: answers today (JSON {date, answered, correct}).
const kFactsGameProgressKey = 'facts-game-progress';

/// Quote of the Day home-screen widget: the one-time introduction on Today
/// (set once it has been shown, whatever the answer) and the number of app
/// opens that reached Today, so it never interrupts a first launch.
const kQuoteWidgetIntroShownKey = 'quote-widget-intro-shown';
const kAppOpenCountKey = 'app-open-count';

/// When this device's supporter first supported Quotely (ISO 8601), from the
/// store's transaction date when known. Shown as "Supporter since ...".
const kSupporterSinceKey = 'supporter-since';

/// Facts game streak: JSON {count, best, last} where last is the local
/// yyyy-MM-dd of the most recent completed round. The round itself
/// ([kFactsGameProgressKey]) now also keeps "results", one bool per answer.
const kFactsGameStreakKey = 'facts-game-streak';

/// Which side of 3.4.0 this install started on: 'new' (first launched on
/// 3.4.0 or later) or 'existing' (had run an older version). Decided once, on
/// the first launch of 3.4.0; see InstallCohort.
const kInstallCohortKey = 'install-cohort';

/// The 3-day starter path on Today, new installs only: JSON with the active
/// days and the steps done and dismissed. See StarterPath.
const kStarterPathKey = 'starter-path';

/// Set once the one-time "Too many notifications?" sheet has been shown to an
/// existing install, whatever the answer.
/// Quotes and facts the backend hid as not genuine: JSON
/// `{"quote:ID": {"r": reason, "by": probable author, "rep": replacement id},
///  "fact:ID": {"r": reason}}` plus "at" (last sync, ISO). See Retractions.
const kRetractionsKey = 'retractions:v1';

const kNotificationTrimShownKey = 'notification-trim-shown';

/// Which first-run flow this install got, decided once on its first launch
/// of a build that has the content-first flow: 'content_first' (a fresh
/// install: straight to Today, setup as cards later) or 'legacy' (it had
/// already been through, or started, the old onboarding pages). Also sent to
/// analytics as the `first_run_flow` user property. See FirstRun.
const kFirstRunFlowKey = 'first-run-flow';

/// Content-first installs: the setup cards on Today and the day-0 counts
/// (JSON). See FirstRunCards.
const kFirstRunCardsKey = 'first-run-cards';

/// Set once `first_content_shown` has been logged for this install.
const kFirstContentLoggedKey = 'first-content-logged';

/// Quote of the day, delivered as a notification scheduled on the device:
/// the local time of day in minutes after midnight (default 8:00), and when
/// the coming days were last scheduled (ISO 8601). See DailyQuote.
const kDailyQuoteMinutesKey = 'daily-quote-minutes';
const kDailyQuoteScheduledAtKey = 'daily-quote-scheduled-at';

/// Set once the one-time move of untouched installs to the calm defaults has
/// run, whatever it changed. See CalmMigration.
const kCalmMigrationDoneKey = 'notification-calm-migrated';

/// Set while Settings → Notifications shows the one-line "we trimmed your
/// notifications" note: until it is dismissed or a kind is changed there.
const kCalmMigrationNoteKey = 'notification-calm-note';

/// Ignored-push backoff: pushes that arrived while the app stayed closed
/// since it was last opened, when it was last opened (ISO 8601), and the
/// kinds the backoff switched off (present only while it is in effect).
/// See PushBackoff.
const kPushIgnoredCountKey = 'push-ignored-count';
const kLastAppOpenKey = 'last-app-open';
const kPushBackoffKindsKey = 'push-backoff-kinds';
