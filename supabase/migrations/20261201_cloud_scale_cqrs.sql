-- Crease Phase 3 — Free-Tier-Optimized Cloud Scale CQRS Migration
-- Adds:
-- 1. public.matches.updated_at + auto-stamp triggers (delta cursor watermark)
-- 2. public.match_live_summary.winner_side (exact result & winner attribution without balls)
-- 3. public.player_match_stats (normalized per-match career stats synced on break/completion)
-- 4. public.pull_user_matches_delta RPC (1 round-trip metadata + summary + stats delta pull)

-- 1. Delta watermark on public.matches
alter table public.matches
  add column if not exists updated_at bigint;

update public.matches
set updated_at = coalesce(updated_at, created_at)
where updated_at is null;

alter table public.matches
  alter column updated_at set default ((extract(epoch from now()) * 1000)::bigint);

create index if not exists idx_matches_updated_at
  on public.matches (updated_at desc);

create or replace function public.touch_match_updated_at()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  new.updated_at := (extract(epoch from now()) * 1000)::bigint;
  return new;
end;
$$;

drop trigger if exists trg_matches_touch_updated_at on public.matches;
create trigger trg_matches_touch_updated_at
  before insert or update on public.matches
  for each row
  execute function public.touch_match_updated_at();

create or replace function public.touch_parent_match_on_summary()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.matches
  set updated_at = greatest(
    coalesce(updated_at, 0),
    coalesce(new.updated_at, (extract(epoch from now()) * 1000)::bigint)
  )
  where id = new.match_id;
  return new;
end;
$$;

drop trigger if exists trg_live_summary_touch_match on public.match_live_summary;
create trigger trg_live_summary_touch_match
  after insert or update on public.match_live_summary
  for each row
  execute function public.touch_parent_match_on_summary();

-- 2. Add winner_side on public.match_live_summary
alter table public.match_live_summary
  add column if not exists winner_side text
  check (winner_side is null or winner_side in ('a', 'b'));

-- 3. Cloud CQRS Career & Team Stats table
create table if not exists public.player_match_stats (
  match_id uuid not null references public.matches(id) on delete cascade,
  player_id uuid not null,
  player_name text not null default '',
  side text not null check (side in ('a', 'b')),
  team_id uuid references public.teams(id) on delete set null,
  team_name text not null default '',
  opponent_team_id uuid references public.teams(id) on delete set null,
  opponent_name text not null default '',
  tournament_id uuid references public.tournaments(id) on delete set null,
  format_label text not null default '',
  is_demo boolean not null default false,
  match_created_at bigint not null,
  innings_batted integer not null default 0 check (innings_batted >= 0),
  runs integer not null default 0 check (runs >= 0),
  balls_faced integer not null default 0 check (balls_faced >= 0),
  fours integer not null default 0 check (fours >= 0),
  sixes integer not null default 0 check (sixes >= 0),
  not_outs integer not null default 0 check (not_outs >= 0),
  highest_score integer not null default 0 check (highest_score >= 0),
  highest_not_out boolean not null default false,
  thirties integer not null default 0 check (thirties >= 0),
  fifties integer not null default 0 check (fifties >= 0),
  hundreds integer not null default 0 check (hundreds >= 0),
  ducks integer not null default 0 check (ducks >= 0),
  innings_bowled integer not null default 0 check (innings_bowled >= 0),
  legal_balls_bowled integer not null default 0 check (legal_balls_bowled >= 0),
  maidens integer not null default 0 check (maidens >= 0),
  runs_conceded integer not null default 0 check (runs_conceded >= 0),
  wickets integer not null default 0 check (wickets >= 0),
  best_bowling_wickets integer not null default 0 check (best_bowling_wickets >= 0),
  best_bowling_runs integer not null default -1,
  fielding_dismissals integer not null default 0 check (fielding_dismissals >= 0),
  catches integer not null default 0 check (catches >= 0),
  stumpings integer not null default 0 check (stumpings >= 0),
  run_outs integer not null default 0 check (run_outs >= 0),
  updated_at bigint not null default ((extract(epoch from now()) * 1000)::bigint),
  primary key (match_id, player_id, side)
);

create index if not exists idx_pub_pms_player
  on public.player_match_stats (player_id, match_created_at desc);

create index if not exists idx_pub_pms_team
  on public.player_match_stats (team_id, match_created_at desc)
  where team_id is not null;

create index if not exists idx_pub_pms_match
  on public.player_match_stats (match_id);

alter table public.player_match_stats enable row level security;

grant select on public.player_match_stats to anon;
grant select, insert, update, delete on public.player_match_stats to authenticated;

drop policy if exists "player_match_stats_select_public" on public.player_match_stats;
create policy "player_match_stats_select_public"
  on public.player_match_stats for select to anon, authenticated
  using (true);

drop policy if exists "player_match_stats_insert_authorized" on public.player_match_stats;
create policy "player_match_stats_insert_authorized"
  on public.player_match_stats for insert to authenticated
  with check (
    exists (
      select 1 from public.matches m
      where m.id = player_match_stats.match_id
        and (
          m.owner_id = (select auth.uid())
          or m.active_scorer_id = (select auth.uid())
          or exists (
            select 1 from public.match_scorers ms
            where ms.match_id = m.id
              and ms.user_id = (select auth.uid())
          )
        )
    )
  );

drop policy if exists "player_match_stats_update_authorized" on public.player_match_stats;
create policy "player_match_stats_update_authorized"
  on public.player_match_stats for update to authenticated
  using (
    exists (
      select 1 from public.matches m
      where m.id = player_match_stats.match_id
        and (
          m.owner_id = (select auth.uid())
          or m.active_scorer_id = (select auth.uid())
          or exists (
            select 1 from public.match_scorers ms
            where ms.match_id = m.id
              and ms.user_id = (select auth.uid())
          )
        )
    )
  )
  with check (
    exists (
      select 1 from public.matches m
      where m.id = player_match_stats.match_id
        and (
          m.owner_id = (select auth.uid())
          or m.active_scorer_id = (select auth.uid())
          or exists (
            select 1 from public.match_scorers ms
            where ms.match_id = m.id
              and ms.user_id = (select auth.uid())
          )
        )
    )
  );

drop policy if exists "player_match_stats_delete_authorized" on public.player_match_stats;
create policy "player_match_stats_delete_authorized"
  on public.player_match_stats for delete to authenticated
  using (
    exists (
      select 1 from public.matches m
      where m.id = player_match_stats.match_id
        and (
          m.owner_id = (select auth.uid())
          or m.active_scorer_id = (select auth.uid())
          or exists (
            select 1 from public.match_scorers ms
            where ms.match_id = m.id
              and ms.user_id = (select auth.uid())
          )
        )
    )
  );

-- 4. Single-round-trip lightweight delta pull (zero ball_events transferred)
create or replace function public.pull_user_matches_delta(
  p_since_ms bigint default 0,
  p_team_ids uuid[] default '{}',
  p_limit integer default 100
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth
as $$
declare
  v_uid uuid := auth.uid();
  v_since bigint := coalesce(p_since_ms, 0);
  v_limit integer := greatest(1, least(coalesce(p_limit, 100), 200));
  v_now_ms bigint := (extract(epoch from now()) * 1000)::bigint;
  v_result jsonb;
begin
  if v_uid is null then
    return jsonb_build_object(
      'server_now_ms', v_now_ms,
      'matches', '[]'::jsonb,
      'summaries', '[]'::jsonb,
      'player_stats', '[]'::jsonb
    );
  end if;

  with eligible_matches as (
    select m.*
    from public.matches m
    where m.is_demo = false
      and (
        m.owner_id = v_uid
        or m.active_scorer_id = v_uid
        or exists (
          select 1 from public.match_scorers ms
          where ms.match_id = m.id and ms.user_id = v_uid
        )
        or (
          coalesce(array_length(p_team_ids, 1), 0) > 0
          and (m.team_a_id = any(p_team_ids) or m.team_b_id = any(p_team_ids))
        )
      )
      and coalesce(m.updated_at, m.created_at) > v_since
    order by coalesce(m.updated_at, m.created_at) desc
    limit v_limit
  )
  select jsonb_build_object(
    'server_now_ms', coalesce(
      (select max(coalesce(em.updated_at, em.created_at)) from eligible_matches em),
      v_since
    ),
    'matches', coalesce((
      select jsonb_agg(to_jsonb(em.*) order by em.created_at desc)
      from eligible_matches em
    ), '[]'::jsonb),
    'summaries', coalesce((
      select jsonb_agg(to_jsonb(s.*))
      from public.match_live_summary s
      join eligible_matches em on em.id = s.match_id
    ), '[]'::jsonb),
    'player_stats', coalesce((
      select jsonb_agg(to_jsonb(pms.*))
      from public.player_match_stats pms
      join eligible_matches em on em.id = pms.match_id
    ), '[]'::jsonb)
  )
  into v_result;

  return v_result;
end;
$$;

grant execute on function public.pull_user_matches_delta(bigint, uuid[], integer) to authenticated;
