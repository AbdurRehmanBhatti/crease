# Changelog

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
