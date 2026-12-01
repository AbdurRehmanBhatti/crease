-- Crease — Match Scheduling (scheduled_at + started_at on matches,
-- 'scheduled' status on match_live_summary, and upcoming_matches in get_live_feed)

-- 1. Schedule timestamps on matches (nullable; existing matches remain instant-start)
alter table public.matches
  add column if not exists scheduled_at bigint;

alter table public.matches
  add column if not exists started_at bigint;

create index if not exists idx_matches_public_scheduled
  on public.matches (scheduled_at asc)
  where visibility = 'public'
    and is_demo = false
    and scheduled_at is not null
    and started_at is null;

-- 2. Allow 'scheduled' status on match_live_summary CQRS projection
alter table public.match_live_summary
  drop constraint if exists match_live_summary_status_check;

alter table public.match_live_summary
  add constraint match_live_summary_status_check
    check (status in ('scheduled', 'live', 'inningsBreak', 'completed', 'abandoned'));

-- 3. Refresh get_live_match_bundle so to_jsonb(m.*) includes scheduled_at & started_at
create or replace function public.get_live_match_bundle(p_match_id uuid)
returns jsonb
language sql
stable
security invoker
set search_path = public
as $$
  with m as (
    select * from public.matches where id = p_match_id limit 1
  )
  select case
    when not exists (select 1 from m) then null
    else jsonb_build_object(
      'match', (select to_jsonb(m.*) from m),
      'teams', coalesce((
        select jsonb_agg(to_jsonb(t.*))
        from public.teams t, m
        where t.id in (m.team_a_id, m.team_b_id)
      ), '[]'::jsonb),
      'players', coalesce((
        select jsonb_agg(jsonb_build_object(
          'id', p.id,
          'team_id', p.team_id,
          'user_id', p.user_id,
          'display_name', p.display_name,
          'role', p.role,
          'designation', p.designation,
          'avatar_url', p.avatar_url,
          'archived', p.archived
        ))
        from public.players p, m
        where p.team_id in (m.team_a_id, m.team_b_id)
           or p.id = any(m.team_a_player_ids || m.team_b_player_ids)
      ), '[]'::jsonb),
      'events', coalesce((
        select jsonb_agg(to_jsonb(b.*) order by b.innings_number, b.sequence_number)
        from public.ball_events b
        where b.match_id = p_match_id
      ), '[]'::jsonb)
    )
  end;
$$;

grant execute on function public.get_live_match_bundle(uuid) to anon, authenticated;

-- 4. Refresh get_live_feed to include public upcoming_matches alongside live_matches & recent_matches
create or replace function public.get_live_feed(
  p_live_limit integer default 30,
  p_recent_limit integer default 20
)
returns jsonb
language sql
stable
security definer
set search_path = public, auth
as $$
  with params as (
    select
      (extract(epoch from now()) * 1000)::bigint as now_ms,
      greatest(1, least(coalesce(p_live_limit, 30), 60)) as lim_live,
      greatest(1, least(coalesce(p_recent_limit, 20), 40)) as lim_recent
  ),
  public_matches_base as (
    select
      m.id,
      coalesce(ta.name, m.team_a) as team_a,
      coalesce(tb.name, m.team_b) as team_b,
      m.team_a_id,
      m.team_b_id,
      ta.logo_url as team_a_logo_url,
      tb.logo_url as team_b_logo_url,
      m.format_label,
      m.overs_limit,
      m.is_test_match,
      m.tournament_id,
      tr.name as tournament_name,
      coalesce(
        nullif(trim(m.venue), ''),
        nullif(trim(tr.location), ''),
        nullif(trim(ta.location), '')
      ) as venue,
      m.scheduled_at,
      s.status,
      s.active_innings,
      s.batting_side,
      s.inn1_batting_side,
      s.inn1_runs,
      s.inn1_wickets,
      s.inn1_overs,
      s.inn2_started,
      s.inn2_batting_side,
      s.inn2_runs,
      s.inn2_wickets,
      s.inn2_overs,
      s.status_line,
      s.last_ball_label,
      s.last_ball_kind,
      s.balls_count,
      s.last_event_at
    from public.matches m
    join public.match_live_summary s on s.match_id = m.id
    join auth.users u on u.id = m.owner_id
    left join public.tournaments tr on tr.id = m.tournament_id
    left join public.teams ta on ta.id = m.team_a_id
    left join public.teams tb on tb.id = m.team_b_id
    where m.is_demo = false
      and coalesce(u.is_anonymous, false) = false
      and (m.visibility = 'public' or coalesce(tr.visibility, 'unlisted') = 'public')
      and s.balls_count > 0
  ),
  live_matches as (
    select b.*
    from public_matches_base b, params p
    where b.status in ('live', 'inningsBreak')
      and (
        (b.is_test_match = false and b.last_event_at >= p.now_ms - 14400000) -- 4 hours
        or (b.is_test_match = true and b.last_event_at >= p.now_ms - 86400000) -- 24 hours
      )
    order by b.last_event_at desc
    limit (select lim_live from params)
  ),
  upcoming_matches as (
    select
      m.id,
      coalesce(ta.name, m.team_a) as team_a,
      coalesce(tb.name, m.team_b) as team_b,
      m.team_a_id,
      m.team_b_id,
      ta.logo_url as team_a_logo_url,
      tb.logo_url as team_b_logo_url,
      m.format_label,
      m.overs_limit,
      m.is_test_match,
      m.tournament_id,
      tr.name as tournament_name,
      coalesce(
        nullif(trim(m.venue), ''),
        nullif(trim(tr.location), ''),
        nullif(trim(ta.location), '')
      ) as venue,
      m.scheduled_at,
      'scheduled'::text as status,
      1::smallint as active_innings,
      m.batting_first_side as batting_side,
      m.batting_first_side as inn1_batting_side,
      0::integer as inn1_runs,
      0::smallint as inn1_wickets,
      '0.0'::text as inn1_overs,
      false as inn2_started,
      null::text as inn2_batting_side,
      0::integer as inn2_runs,
      0::smallint as inn2_wickets,
      '0.0'::text as inn2_overs,
      coalesce(s.status_line, 'Scheduled') as status_line,
      null::text as last_ball_label,
      'normal'::text as last_ball_kind,
      0::integer as balls_count,
      m.scheduled_at as last_event_at
    from public.matches m
    join auth.users u on u.id = m.owner_id
    left join public.match_live_summary s on s.match_id = m.id
    left join public.tournaments tr on tr.id = m.tournament_id
    left join public.teams ta on ta.id = m.team_a_id
    left join public.teams tb on tb.id = m.team_b_id
    cross join params p
    where m.is_demo = false
      and coalesce(u.is_anonymous, false) = false
      and (m.visibility = 'public' or coalesce(tr.visibility, 'unlisted') = 'public')
      and m.scheduled_at is not null
      and m.started_at is null
      and coalesce(s.balls_count, 0) = 0
      and not (-1 = any(coalesce(m.declared_innings, '{}'::integer[])))
      and m.scheduled_at >= p.now_ms - 7200000      -- up to 2h past kickoff
      and m.scheduled_at <= p.now_ms + 1209600000   -- next 14 days
    order by m.scheduled_at asc
    limit 20
  ),
  recent_matches as (
    select b.*
    from public_matches_base b
    where b.status in ('completed', 'abandoned')
    order by b.last_event_at desc
    limit (select lim_recent from params)
  ),
  public_tournaments as (
    select
      tr.id,
      tr.name,
      tr.location,
      tr.format_label,
      tr.structure,
      tr.start_date,
      tr.end_date,
      tr.created_at,
      (
        select count(*)::int
        from public.tournament_teams tt
        where tt.tournament_id = tr.id
      ) as team_count,
      (
        select count(*)::int
        from live_matches lm
        where lm.tournament_id = tr.id
      ) as live_match_count,
      (
        select count(*)::int
        from public.matches m2
        join public.match_live_summary s2 on s2.match_id = m2.id
        where m2.tournament_id = tr.id
          and m2.is_demo = false
          and s2.status = 'completed'
      ) as completed_match_count,
      coalesce((
        select max(s3.last_event_at)
        from public.matches m3
        join public.match_live_summary s3 on s3.match_id = m3.id
        where m3.tournament_id = tr.id
          and m3.is_demo = false
      ), tr.created_at) as latest_activity
    from public.tournaments tr
    join auth.users u on u.id = tr.owner_id
    where tr.visibility = 'public'
      and coalesce(u.is_anonymous, false) = false
  )
  select jsonb_build_object(
    'server_now_ms', (select now_ms from params),
    'live_matches', coalesce((
      select jsonb_agg(to_jsonb(lm.*) order by lm.last_event_at desc)
      from live_matches lm
    ), '[]'::jsonb),
    'upcoming_matches', coalesce((
      select jsonb_agg(to_jsonb(um.*) order by um.scheduled_at asc)
      from upcoming_matches um
    ), '[]'::jsonb),
    'recent_matches', coalesce((
      select jsonb_agg(to_jsonb(rm.*) order by rm.last_event_at desc)
      from recent_matches rm
    ), '[]'::jsonb),
    'tournaments', coalesce((
      select jsonb_agg(to_jsonb(pt.*) order by pt.live_match_count desc, pt.latest_activity desc)
      from (
        select t.* from public_tournaments t, params p
        where t.team_count >= 2
          and (
            t.live_match_count > 0
            or t.latest_activity >= p.now_ms - 1209600000 -- 14 days
            or (
              t.start_date is not null
              and t.end_date is not null
              and t.start_date <= p.now_ms
              and t.end_date >= p.now_ms - 86400000
            )
          )
        order by t.live_match_count desc, t.latest_activity desc
        limit 20
      ) pt
    ), '[]'::jsonb)
  );
$$;

grant execute on function public.get_live_feed(integer, integer) to anon, authenticated;
