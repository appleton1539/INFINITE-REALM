create or replace function private.ir_settle_instance(
  p_instance_id uuid,
  p_difficulty smallint,
  p_completion_percent smallint
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_role public.ir_role;
  v_base integer;
  v_echo_reward integer;
  v_top_score integer;
  v_top_count integer;
  v_winner uuid;
  v_settlement uuid;
  v_member record;
  v_balance bigint;
begin
  if v_actor is null then
    raise exception '請先登入。' using errcode='28000';
  end if;
  if p_instance_id is null or p_difficulty not between 1 and 10
     or p_completion_percent not between 0 and 100 then
    raise exception '副本難度或完成度超出允許範圍。' using errcode='22023';
  end if;
  select role into v_role from public.profiles where id=v_actor;
  if v_role is null or v_role not in ('gm','admin') then
    raise exception '只有該副本 GM 或一般管理員可以結算。' using errcode='42501';
  end if;

  select * into v_instance from public.instances where id=p_instance_id for update;
  if not found or v_instance.status <> 'active' then
    raise exception '只有進行中的副本可以結算。' using errcode='22023';
  end if;
  if v_instance.gm_id <> v_actor and v_role <> 'admin' then
    raise exception '只有該副本 GM 或一般管理員可以結算。' using errcode='42501';
  end if;
  if exists(select 1 from public.instance_settlements where instance_id=p_instance_id) then
    raise exception '此副本已結算，不能重複發放貨幣。' using errcode='23505';
  end if;

  select base_world_echoes into v_base
  from public.instance_reward_rules where difficulty=p_difficulty;
  if v_base is null then
    raise exception '找不到此難度的世界迴響獎勵規則。' using errcode='22023';
  end if;
  v_echo_reward := floor(v_base * p_completion_percent / 100.0)::integer;

  if p_completion_percent > 0 and exists (
    select 1
    from public.instance_members m
    where m.instance_id = p_instance_id
      and m.status = 'approved'
      and not exists (
        select 1 from public.instance_contributions c
        where c.instance_id = p_instance_id and c.user_id = m.user_id
      )
  ) then
    raise exception '尚有正式參與者未完成貢獻評分，不能結算。' using errcode='22023';
  end if;

  select max(contribution_score),count(*) filter(where contribution_score=(select max(c2.contribution_score) from public.instance_contributions c2 where c2.instance_id=p_instance_id))
  into v_top_score,v_top_count
  from public.instance_contributions
  where instance_id=p_instance_id;
  if p_completion_percent > 0 then
    if v_top_score is null or v_top_count=0 then
      raise exception '尚未記錄玩家貢獻，不能發放世界之心。' using errcode='22023';
    end if;
    if v_top_count > 1 then
      raise exception '最高貢獻分數並列，請 GM 調整分數後再結算，世界之心每場只能發給一人。' using errcode='22023';
    end if;
    select user_id into v_winner
    from public.instance_contributions
    where instance_id=p_instance_id and contribution_score=v_top_score;
  end if;

  insert into public.instance_settlements(
    instance_id,difficulty,completion_percent,world_echoes_per_player,
    world_heart_winner,settled_by
  ) values (
    p_instance_id,p_difficulty,p_completion_percent,v_echo_reward,v_winner,v_actor
  ) returning id into v_settlement;

  for v_member in
    select user_id from public.instance_members
    where instance_id=p_instance_id and status='approved'
  loop
    insert into public.world_currency_accounts(user_id) values(v_member.user_id)
    on conflict(user_id) do nothing;

    if v_echo_reward > 0 then
      update public.world_currency_accounts
      set world_echoes=world_echoes+v_echo_reward,updated_at=now()
      where user_id=v_member.user_id
      returning world_echoes into v_balance;
      insert into public.world_currency_transactions(
        user_id,currency,amount,balance_after,transaction_type,instance_id,reason
      ) values (
        v_member.user_id,'world_echoes',v_echo_reward,v_balance,
        'instance_reward',p_instance_id,
        '副本結算：難度 '||p_difficulty::text||'，完成度 '||p_completion_percent::text||'%'
      );
    end if;

    if v_member.user_id=v_winner then
      update public.world_currency_accounts
      set world_hearts=world_hearts+1,updated_at=now()
      where user_id=v_member.user_id
      returning world_hearts into v_balance;
      insert into public.world_currency_transactions(
        user_id,currency,amount,balance_after,transaction_type,instance_id,reason
      ) values (
        v_member.user_id,'world_hearts',1,v_balance,
        'instance_reward',p_instance_id,
        '副本最高貢獻獎勵：世界之心'
      );
    end if;
  end loop;

  update public.instances
  set status='completed',ended_at=now(),updated_at=now()
  where id=p_instance_id;

  return jsonb_build_object(
    'settlement_id',v_settlement,
    'world_echoes_per_player',v_echo_reward,
    'world_heart_winner',v_winner,
    'world_hearts_awarded',case when v_winner is null then 0 else 1 end,
    'completion_percent',p_completion_percent,
    'difficulty',p_difficulty
  );
end;
$$;

