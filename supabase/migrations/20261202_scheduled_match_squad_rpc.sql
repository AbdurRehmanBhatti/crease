-- ============================================================================
-- Scheduled Match Side-Scoped Squad Updates
-- Allows Team A owner OR match scheduler to update Team A's pre-match lineup,
-- and strictly Team B owner to update Team B's pre-match lineup (roster-only
-- for linked clubs). Viewers remain read-only.
-- ============================================================================

create or replace function public.update_scheduled_match_squad(
  p_match_id uuid,
  p_side text,
  p_player_ids uuid[]
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_match public.matches%rowtype;
  v_team_id uuid;
  v_is_team_owner boolean := false;
  v_valid_ids uuid[];
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;
  if p_side not in ('a', 'b') then
    raise exception 'Invalid side';
  end if;

  select * into v_match
  from public.matches
  where id = p_match_id
  for update;

  if not found then
    return false;
  end if;

  if v_match.started_at is not null or exists (
    select 1 from public.ball_events be where be.match_id = p_match_id
  ) then
    raise exception 'Match has already started';
  end if;

  v_team_id := case when p_side = 'a' then v_match.team_a_id else v_match.team_b_id end;
  if v_team_id is not null then
    select exists (
      select 1 from public.teams t
      where t.id = v_team_id and t.owner_id = v_uid
    ) into v_is_team_owner;
  end if;

  if p_side = 'a' then
    if not (v_is_team_owner or v_match.owner_id = v_uid) then
      raise exception 'Not authorized to edit Team A squad';
    end if;
  else
    if v_team_id is not null then
      if not v_is_team_owner then
        raise exception 'Not authorized to edit opposition team squad';
      end if;
    else
      if v_match.owner_id <> v_uid then
        raise exception 'Not authorized to edit match squad';
      end if;
    end if;
  end if;

  if v_team_id is not null then
    select coalesce(array_agg(p.id order by u.ord), '{}'::uuid[])
    into v_valid_ids
    from unnest(coalesce(p_player_ids, '{}'::uuid[])) with ordinality as u(pid, ord)
    join public.players p
      on p.id = u.pid
     and p.team_id = v_team_id
     and coalesce(p.is_archived, false) = false;
  else
    v_valid_ids := coalesce(p_player_ids, '{}'::uuid[]);
  end if;

  if p_side = 'a' then
    update public.matches
       set team_a_player_ids = v_valid_ids,
           updated_at = (extract(epoch from now()) * 1000)::bigint
     where id = p_match_id;
  else
    update public.matches
       set team_b_player_ids = v_valid_ids,
           updated_at = (extract(epoch from now()) * 1000)::bigint
     where id = p_match_id;
  end if;

  return true;
end;
$$;

revoke all on function public.update_scheduled_match_squad(uuid, text, uuid[]) from public;
grant execute on function public.update_scheduled_match_squad(uuid, text, uuid[]) to authenticated;
