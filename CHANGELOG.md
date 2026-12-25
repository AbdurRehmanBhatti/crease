# Changelog

## 1.7.0+9 — 2026-12-25

### Added
- **Visual Tournament Knockout Bracket**: Added a connected horizontal bracket tree (`TournamentKnockoutBracket`) with exact winner connector lines for 2–16 team brackets (including bye rounds), winner highlighting, champion banner, and read-only spectator mode across Standings and Fixtures tabs.
- **QR Code & 6-Box PIN Handover / Team Invites**: Upgraded `Hand Over Scoring`, `Join as Scorer`, `Invite to Team`, and `Join Team` sheets with scannable QR codes (`CreaseQrCodeCard`), 6-box auto-submit PIN entry (`CreasePinCodeInput`), and `?scorer-code=` / `crease://join-scorer/` deep links with Google Play install fallback on the live web scorecard.
- **Combined Opening Players Sheet**: Consolidated Ball 1 setup (`showOpeningPlayersSheet`) so Striker, Non-Striker, and Opening Bowler are confirmed in one step before recording the first delivery (runs, extras, or wickets).
- **Offline Bundled Fonts & Disk-Cached Avatars**: Bundled `Barlow` and `Plus Jakarta Sans` font assets offline (`allowRuntimeFetching = false`) and migrated network avatars/logos to `CachedNetworkImage`.

### Changed
- **Touch Ergonomics, Chart Accessibility & Web Scorecard**: Expanded interactive targets to `>= 48dp`, added dynamic `Semantics` labels and RTL mirroring on Worm/Manhattan charts, locked tab swiping during chart scrubbing, respected reduced-motion preferences, and updated `docs/index.html` with dark-mode WCAG AA contrast and mobile stacking.
- **Unified Sheets, Toasts & Virtualized Lists**: Standardized all modal sheets on `showCreaseSheet`, replaced stacked `SnackBar`s with de-stacked `showCreaseToast`, virtualized long Overs, Matches, Search, and Squad lists, and paused Live tab polling when offstage.

### Fixed
- **Security & Input Hardening**: Enforced magic-byte validation and a 2 MB cap on avatar uploads, and enforced name length limits.
- **Overflow, Lifecycle & Contrast Fixes**: Resolved worst-case narrow-screen/200%-scale UI overflows and UTF-16 monogram crashes, disposed sheet `TextEditingController`s cleanly, fixed keyboard inset handling in `MatchTeamPickerSheet`, added offline error/retry states in Search, prevented locked-tree `setState` on mid-scrub chart unmount, and fixed dark-mode button foreground contrast.

## 1.6.0+8 — 2026-12-23

### Added
- **Floating Pill Dock & Detached Action CTA**: Upgraded Home bottom navigation to a solid, GPU-light full-width floating pill dock paired with a compact self-describing floating action button (`+ Match`, `+ Team`, `+ Tournament`) and re-tap scroll-to-top.
- **Floating "Now Scoring" Live Mini-Pill**: Displays a 1-tap `Resume →` live score pill above the dock whenever an active local match is running while browsing Live, Teams, or Tournaments.
- **1:1 Finger-Tracked Gliding Pill Tabs & Sticky Score Strip**: Added `CreaseSegmentedPill` and `CreaseTabBarPill` (binding directly to `TabController.animation` for 1:1 horizontal swipe tracking) across Match Center, Pre-Match Centre, Player Profile, Team Hub, Tournament Detail, Home, and Live, plus a sticky Match Center score strip with 1-tap `Resume scoring` and floating obsidian pill toasts.
- **Paused Match State Separation**: Local unfinished matches idle for 4+ hours (24+ hours for Tests) now appear under a dedicated `Paused` section and display `PAUSED` badges consistently across Home, Match Center, Scoring, Player Matches, Team Matches, Tournament Fixtures, and Search.
- **High-Contrast Themes & Accessibility**: Added `CreaseTheme.highContrastLight()` / `highContrastDark()`, live-region `Semantics` on the live score, Dynamic Type resilience on scoring keys/pills, and Urdu RTL directional layout fixes.

### Changed
- **Frame-0 Optimistic Scoring & Micro-Animations**: Scoring, Undo, and Redo now update the UI and fire haptics on frame 0 via a serialized FIFO SQLite write queue; added instant pointer-down keypad compression, odometer score roll (up on runs, down on Undo), symmetric overlay pill exits, striker glide + swap rotations, `ScoringSyncPill` morph (`Offline` → `Syncing…` → `Synced`), and two-pulse celebratory milestone haptics.
- **Native Navigation & Optical Typography**: Registered unified `PageTransitionsTheme` (iOS swipe-back + Android 14+ predictive back), added `PopScope` + `IndexedStack` tab state preservation on Home, calibrated optical tracking/leading in `CreaseTheme`, and separated dark-mode OLED surface tiers.

### Fixed
- **Edge-to-Edge Safe-Area & Live Tab Bugs**: Added `SafeArea(top: false)` on Player Profile, Team Hub, Tournament Detail, and Search to prevent content clipping behind Android's 3-button nav bar; isolated `LiveTabView`'s `Matches` filter, fixed bottom dock clearance across all branches, and closed the Live filter pill border.
- **Daylight Contrast & Chart Scrubbing**: Fixed `1.69:1` daylight gold contrast on `TournamentChampionCard` and `MatchCompleteSheet`, fixed Worm chart finger-jump layout shift with 1:1 continuous hairline scrubbing, removed iOS double-haptics on `LiveBroadcastToggleTile`, and fixed `'Schedule match'` empty-state routing + Custom Overs inline validation.

## 1.5.0+7 — 2026-12-21

### Added
- **Full Any-Ball Editing**: Edit any delivery—including earlier overs from Match Center's Overs tab—across Runs, Extras (`Wide`, `No ball`, `Bye`, `Leg bye`), and Wickets (dismissal type, batter out, fielder, run-out runs), with clean CricketEngine recalculation.
- **Interactive Match Charts & Drill-Downs**: Added tap/drag scrubbing on Worm & Manhattan charts, plus direct drill-downs from Match MVP, Top Performers, Squad pills, Recent Form chips, Overs timeline deliveries, and Tournament Standings.
- **Live Broadcast Celebration Cues & Milestone Gold**: Added non-blocking broadcast event pills (`FOUR`, `SIX`, `WICKET`, `50*`, `100*`, `50/100 PARTNERSHIP`, `HAT-TRICK`, `5-WICKET HAUL`), score pulse feedback, and Milestone Gold accents for MVPs, milestones, and tournament champions.
- **Fluid Motion Polish**: Added gliding segmented-control thumbs, animated count-up numerals, animated Worm/Manhattan chart draws, sweeping partnership & win/loss bars, pop-in over timeline balls, and smooth tab/route transitions.

### Changed
- **Broadcast Surface Hierarchy (Light & Dark)**: Upgraded Live, Match Center, Pre-Match, and Tournament hero cards with a daylight Pitch-Mint broadcast card in Light Mode and an elevated obsidian broadcast surface in Dark Mode, plus WCAG AA contrast polish.
- **Scoring & Sync Performance Overhaul**: Memoized live match derivation and isolated transient UI overlays (`ValueNotifier`s) so ball taps derive once instead of 5–7×; skipped redundant cloud sync round-trips for already-synced matches; added DB v24 SQLite indexes; guarded `GlassSurface` keyboard rebuilds; added DPR-scaled `cacheWidth` on avatar/logo images; isolated the 1s Pre-Match countdown timer; and replaced `O(T × M)` / `O(F × M)` scans in Teams and Tournaments with `O(1)` lookup maps.

### Fixed
- **Non-Blocking Undo/Redo Pill**: Replaced the bottom Undo `SnackBar` (which covered the scoring keypad) with an auto-dismissing top floating Undo/Redo pill.
- **MCC Laws Compliance**: Disallowed `No ball (+1)` delivery selection for `Hit wicket` and `Stumped` dismissals (restricting No-ball wickets to `Run out`).
- **Layout & Ergonomics Polish**: Fixed bottom overflow in the Match MVP formula sheet, fixed Free Hit + recent-wicket pill clipping on compact screens, expanded touch targets, and removed accidental long-press delete on Home match cards.

## 1.4.0+6 — 2026-12-02

### Added
- **Match Scheduling & Pre-Match Centre**: Schedule fixtures ahead of time with date, time, and optional venue; view countdown chips on Home and Team cards, share a Schedule Poster PNG, and inspect Pre-Match Centre (`Summary · Squads · Head to Head`).
- **Side-Scoped Pre-Match Squads**: Team owners and match schedulers pick their Playing XI directly from their club roster (`update_scheduled_match_squad` RPC) with real-time sync across devices, while opposition club squads remain read-only until kickoff.
- **Scale & Performance (Phases 1–3)**: Added SQLite `match_summaries` with keyset pagination and Home filter rail (`All · Live · Upcoming · Completed`), `player_match_stats` pre-aggregated career stats, lazy ball hydration, and incremental cloud delta sync (`pull_user_matches_delta`).

### Changed
- **Redesigned Team & Player Matches Tabs**: Upgraded `TeamMatchesTab` and `PlayerMatchesTab` with `Live` / `Upcoming` / `WON` / `LOST` status pills, opponent-first headers, tabular `Barlow` scoreboard & `BAT` / `BOWL` stat chips, and auto-scrolling filter pills.
- **Modularized Home Screen**: Extracted `home_match_cards.dart`, `home_shell_widgets.dart`, and `home_tournaments_slivers.dart` from `home_screen.dart`.

### Fixed
- **Instant Global Search**: Moved `SearchScreen` summary and career-stats loading off the navigation tap path so Search opens immediately.

## 1.3.0+5 — 2026-11-30

### Added
- **Gully & Tape-Ball Custom Match Rules**: Added a collapsible `Match Rules` section in Quick Match and Create Tournament supporting custom `Players per side` (2–11), `Last Man Stands` solo batting (holding strike on odd runs and over end with a live crease badge), and `Max overs per bowler` quota warnings (`Max Xov` pill + `Bowl anyway` dialog).
- **Toss Record**: Added 1-tap toss recording (winner + Bat/Bowl) in Quick Match and Tournament fixtures, displayed on the Scorecard Overview and Match Summary Poster PNG.
- **ICC Free Hit Indicator**: Added automatic Free Hit tracking after no-balls in limited-overs matches (carrying over on wides/penalties/retired-hurt), an animated `FREE HIT · Run out only` pill in Scoring, and auto-defaulting Wicket recording to `Run out`.

### Changed
- **Batter & Bowler Sheet UX**: Kept Next Batter and Next Bowler sheets open with inline loading spinners until the selection is applied.

### Fixed
- **HomeScreen Refresh Loop & Scoring Lag**: Fixed a re-entrant `directoryNotifier` loop in `HomeScreen` that caused runaway `get_public_live_count` RPC calls and progressively slowed down scoring after adding players mid-match; added structural snapshot equality, load concurrency guards, and a 30s cooldown on live count fetches.
- **Rapid-Tap Bowler Bypass**: Added a synchronous ball-recording mutex and bowler-sheet guard so rapid scoring at the end of an over cannot bypass next-bowler selection.

## 1.2.0+4 — 2026-11-27

### Added
- **Public Live Tab**: Added a 4th `Live` navigation tab (`Matches · Live · Teams · Tournaments`) with `All`, `Matches`, `Tournaments`, and `Recent` filters, live tournament strip, broadcast match cards with last-ball pills (`4`, `6`, `W`), quiet-hours recent results fallback, and an ambient live dot on the nav bar.
- **Unlisted-by-Default Go Live Controls**: Added a consistent `Show on Live tab` / `Go live` toggle across Quick Match setup, Scoring Match Options (with `PUBLIC` header pill), Home match cards, Create Tournament, and the Tournament Detail owner visibility bar (cascading visibility to fixtures).
- **CQRS Live Summary Architecture**: Added `public.match_live_summary`, `get_live_feed`, `get_public_live_count`, and `set_tournament_visibility` RPCs with automatic zombie-match freshness gating (4h limited-overs / 24h Test) and tournament quality gating (2+ teams & 14-day/active-window freshness).

### Changed
- **Incremental Live Scorecards**: Upgraded `ScorecardScreen` to apply incoming Supabase Realtime `ball_events` `INSERT` payloads directly in memory (`0` extra database reads per ball), falling back to full bundle fetch on edits/voids or match rule changes.
- **Smoother Tournament Creation**: Kept the New Tournament sheet open with an inline `Creating tournament…` button loader while saving & syncing, updating `My Tournaments` immediately without a pop-in delay.

### Fixed
- Refreshed `get_live_match_bundle` and hardened `pullRemoteMatchToLocal` so pulling a remote match never resets a match's `public` visibility or `venue`.

## 1.1.0+3 — 2026-11-27

### Added
- Live team roster sync via scoped Supabase Realtime on Team Detail, background pull on open and app resume, pull-to-refresh on Overview & Players tabs, and batched roster sync on cold start and Home refresh.
- Multi-team player spot linking in Edit Profile (`Linked team spots`) with per-team pickers so players belonging to multiple squads can link each club independently without name collisions.
- Google Play Flexible In-App Updates (native half-page Play Store update prompt with background download and in-app Restart banner).
- Firebase Crashlytics integration for production crash reporting and automatic R8 symbol mapping upload.

### Fixed
- Prevented routine owner squad syncs from overwriting remote teammate claims (`user_id`, `claimed_at`, `avatar_url`) when local SQLite cache is stale.
- Fixed cross-team unlinking when linking a player spot or updating/removing a profile avatar across multiple teams.

## 1.0.0+2 — 2026-11-26
### Security & Hardening
- Hardened backend invite & scorer handover flows with private RLS-locked tables, CSPRNG 6-digit codes, 30-minute single-use handover TTL, and server-side rate limiting.
- Removed raw user IDs from public discovery payloads and added fail-closed column integrity guards across matches, ball events, players, teams, and tournaments.
- Disabled Android backup (`allowBackup="false"`) and cleartext traffic (`usesCleartextTraffic="false"`), enabled R8 shrinking/obfuscation, and enforced release keystore signing.
- Added strict HTTPS image URL allowlists, canonical UUID validation on deep links & filters, 8-character sign-up password minimum, and pinned SRI + CSP on the live web scorecard.

## 1.0.0+1 — 2026-11-26

### Added
- Offline-first ball-by-ball cricket scoring with 1-tap runs, extras, wickets, and any-ball undo/edit.
- Quick Match setup supporting custom overs, T10, T20, ODI, multi-innings Test matches, and in-match Super Overs.
- Match Center with full batting/bowling scorecards, Worm & Manhattan charts, Match MVP points, and shareable live web links & Match Summary Posters.
- Teams & Squads with custom team logos, Team Profile IDs, Captain/VC/WK designations, and 6-digit teammate invite codes.
- Tournaments (League + Knockout, Knockout, Open) with automatic fixtures, live Points Table, and ICC-compliant Net Run Rate (NRR).
- Local-only Guest Mode with just-in-time Email / Google Sign-In cloud backup, Scorer Handover ("Pass the Baton"), and in-app Account Deletion.
