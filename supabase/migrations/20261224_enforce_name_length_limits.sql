-- Enforce realistic upper-bound length constraints matching client maxLength (48 chars)
-- Using NOT VALID so any legacy rows are not blocked during migration, while all new
-- inserts and updates are strictly validated.

alter table public.teams
  drop constraint if exists teams_name_max_len,
  add constraint teams_name_max_len
    check (char_length(trim(name)) <= 48) not valid;

alter table public.players
  drop constraint if exists players_display_name_max_len,
  add constraint players_display_name_max_len
    check (char_length(trim(display_name)) <= 48) not valid;

alter table public.matches
  drop constraint if exists matches_team_a_max_len,
  add constraint matches_team_a_max_len
    check (char_length(trim(team_a)) <= 48) not valid,
  drop constraint if exists matches_team_b_max_len,
  add constraint matches_team_b_max_len
    check (char_length(trim(team_b)) <= 48) not valid,
  drop constraint if exists matches_format_label_max_len,
  add constraint matches_format_label_max_len
    check (char_length(trim(format_label)) <= 20) not valid;

alter table public.tournaments
  drop constraint if exists tournaments_name_max_len,
  add constraint tournaments_name_max_len
    check (char_length(trim(name)) <= 60) not valid,
  drop constraint if exists tournaments_location_max_len,
  add constraint tournaments_location_max_len
    check (location is null or char_length(trim(location)) <= 80) not valid;
