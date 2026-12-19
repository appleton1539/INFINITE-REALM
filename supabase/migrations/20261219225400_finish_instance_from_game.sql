create or replace function public.finish_instance_with_settlement(
  p_instance_id uuid,
  p_difficulty smallint,
  p_completion_percent smallint,
  p_contributions jsonb default '[]'::jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_role public.ir_role;
  v_instance public.instances%rowtype;
  v_members uuid[];
  v_seen_members uuid[] := array[]::uuid[];
  v_base integer;
  v_echo_reward integer;
  v_top_score integer;
  v_top_count integer;
  v_winner uuid;
  v_settlement uuid;
  v_balance bigint;
  v_member_id uuid;
  v_item jsonb;
  v_user_id uuid;
  v_score integer;
  v_note text;
  v_input_count integer;
begin
  if v_actor is null then
    raise exception '請先登入。' using errcode = '28000';
  end if;
  if p_instance_id is null
     or p_difficulty is null
     or p_difficulty not between 1 and 10
     or p_completion_percent is null
     or p_completion_percent not between 0 and 100
     or p_contributions is null
     or jsonb_typeof(p_contributions) <> 'array' then
    raise exception '副本結算資料格式不正確。' using errcode = '22023';
  end if;

  select role into v_role
  from public.profiles
  where id = v_actor;

  select * into v_instance
  from public.instances
  where id = p_instance_id
  for update;
  if not found then
    raise exception '找不到此副本。' using errcode = 'P0002';
  end if;
  if v_instance.gm_id <> v_actor and coalesce(v_role::text, '') <> 'admin' then
    raise exception '只有此副本 GM 或一般管理員可以結算。' using errcode = '42501';
  end if;
  if v_instance.status <> 'active' then
    raise exception '只有進行中的副本可以結算。' using errcode = '22023';
  end if;
  if v_instance.test_mode then
    raise exception '測試副本必須使用零獎勵結束流程。' using errcode = '22023';
  end if;
  if exists (
    select 1
    from public.instance_settlements
    where instance_id = p_instance_id
  ) then
    raise exception '此副本已結算，不能重複發放貨幣。' using errcode = '23505';
  end if;

  perform m.id
  from public.instance_members m
  where m.instance_id = p_instance_id
    and m.status = 'approved'
  order by m.id
  for update;

  select coalesce(array_agg(m.user_id order by m.user_id), array[]::uuid[])
  into v_members
  from public.instance_members m
  where m.instance_id = p_instance_id
    and m.status = 'approved';

  v_input_count := jsonb_array_length(p_contributions);
  if p_completion_percent > 0
     and v_input_count <> coalesce(cardinality(v_members), 0) then
    raise exception '請為每位正式參與者輸入貢獻分數。' using errcode = '22023';
  end if;

  for v_item in
    select value from jsonb_array_elements(p_contributions)
  loop
    if jsonb_typeof(v_item) <> 'object'
       or coalesce(v_item->>'user_id', '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
       or jsonb_typeof(v_item->'score') <> 'number'
       or coalesce(v_item->>'score', '') !~ '^[0-9]{1,5}$'
       or (v_item ? 'note' and jsonb_typeof(v_item->'note') not in ('string', 'null')) then
      raise exception '貢獻分數資料格式不正確。' using errcode = '22023';
    end if;

    v_user_id := (v_item->>'user_id')::uuid;
    v_score := (v_item->>'score')::integer;
    v_note := coalesce(v_item->>'note', '');
    if v_score < 0 or v_score > 10000 or char_length(v_note) > 300 then
      raise exception '貢獻分數或備註超出允許範圍。' using errcode = '22023';
    end if;
    if not v_user_id = any(v_members) or v_user_id = any(v_seen_members) then
      raise exception '貢獻評分包含非正式參與者或重複玩家。' using errcode = '22023';
    end if;

    insert into public.instance_contributions(
      instance_id, user_id, contribution_score, contribution_note, updated_by, updated_at
    ) values (
      p_instance_id, v_user_id, v_score, btrim(v_note), v_actor, now()
    )
    on conflict(instance_id, user_id) do update
    set contribution_score = excluded.contribution_score,
        contribution_note = excluded.contribution_note,
        updated_by = excluded.updated_by,
        updated_at = now();

    v_seen_members := array_append(v_seen_members, v_user_id);
  end loop;

  if p_completion_percent > 0
     and coalesce(cardinality(v_seen_members), 0) <> coalesce(cardinality(v_members), 0) then
    raise exception '請為每位正式參與者輸入貢獻分數。' using errcode = '22023';
  end if;

  select base_world_echoes into v_base
  from public.instance_reward_rules
  where difficulty = p_difficulty;
  if v_base is null then
    raise exception '找不到此難度的世界迴響獎勵規則。' using errcode = '22023';
  end if;
  v_echo_reward := floor(v_base * p_completion_percent / 100.0)::integer;

  if p_completion_percent > 0 then
    select max(c.contribution_score),
           count(*) filter (where c.contribution_score = (
             select max(c2.contribution_score)
             from public.instance_contributions c2
             where c2.instance_id = p_instance_id
               and c2.user_id = any(v_members)
           ))
    into v_top_score, v_top_count
    from public.instance_contributions c
    where c.instance_id = p_instance_id
      and c.user_id = any(v_members);

    if v_top_score is null or v_top_count = 0 then
      raise exception '尚未記錄玩家貢獻，不能發放世界之心。' using errcode = '22023';
    end if;
    if v_top_count > 1 then
      raise exception '最高貢獻分數並列，請調整分數後再結算。' using errcode = '22023';
    end if;

    select c.user_id into v_winner
    from public.instance_contributions c
    where c.instance_id = p_instance_id
      and c.user_id = any(v_members)
      and c.contribution_score = v_top_score;
  end if;

  insert into public.instance_settlements(
    instance_id, difficulty, completion_percent, world_echoes_per_player,
    world_heart_winner, settled_by
  ) values (
    p_instance_id, p_difficulty, p_completion_percent, v_echo_reward, v_winner, v_actor
  ) returning id into v_settlement;

  foreach v_member_id in array v_members
  loop
    insert into public.world_currency_accounts(user_id)
    values (v_member_id)
    on conflict(user_id) do nothing;

    if v_echo_reward > 0 then
      update public.world_currency_accounts
      set world_echoes = world_echoes + v_echo_reward,
          updated_at = now()
      where user_id = v_member_id
      returning world_echoes into v_balance;

      insert into public.world_currency_transactions(
        user_id, currency, amount, balance_after, transaction_type, instance_id, reason
      ) values (
        v_member_id, 'world_echoes', v_echo_reward, v_balance, 'instance_reward',
        p_instance_id,
        '副本結算：難度 ' || p_difficulty::text || '，完成度 ' || p_completion_percent::text || '%'
      );
    end if;

    if v_member_id = v_winner then
      update public.world_currency_accounts
      set world_hearts = world_hearts + 1,
          updated_at = now()
      where user_id = v_member_id
      returning world_hearts into v_balance;

      insert into public.world_currency_transactions(
        user_id, currency, amount, balance_after, transaction_type, instance_id, reason
      ) values (
        v_member_id, 'world_hearts', 1, v_balance, 'instance_reward',
        p_instance_id, '副本最高貢獻獎勵：世界之心'
      );
    end if;
  end loop;

  update public.instances
  set status = 'completed',
      ended_at = now(),
      updated_at = now()
  where id = p_instance_id;

  return jsonb_build_object(
    'settlement_id', v_settlement,
    'world_echoes_per_player', v_echo_reward,
    'world_heart_winner', v_winner,
    'world_hearts_awarded', case when v_winner is null then 0 else 1 end,
    'completion_percent', p_completion_percent,
    'difficulty', p_difficulty
  );
end;
$function$;

revoke all on function public.finish_instance_with_settlement(uuid, smallint, smallint, jsonb)
from public, anon, authenticated;
grant execute on function public.finish_instance_with_settlement(uuid, smallint, smallint, jsonb)
to authenticated;
