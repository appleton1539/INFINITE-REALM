create table public.world_currency_accounts (
  user_id uuid primary key references auth.users(id) on delete cascade,
  world_echoes bigint not null default 0 check (world_echoes >= 0),
  world_hearts bigint not null default 0 check (world_hearts >= 0),
  updated_at timestamptz not null default now()
);

create table public.world_currency_transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete restrict,
  currency text not null check (currency in ('world_echoes','world_hearts')),
  amount bigint not null check (amount <> 0),
  balance_after bigint not null check (balance_after >= 0),
  transaction_type text not null check (transaction_type in ('instance_reward','purchase','refund','admin_adjustment')),
  instance_id uuid references public.instances(id) on delete set null,
  reason text not null check (char_length(btrim(reason)) between 2 and 300),
  created_at timestamptz not null default now()
);

create index world_currency_transactions_user_created_idx
  on public.world_currency_transactions(user_id, created_at desc);
create index world_currency_transactions_instance_idx
  on public.world_currency_transactions(instance_id, created_at desc);

create table public.instance_contributions (
  id uuid primary key default gen_random_uuid(),
  instance_id uuid not null references public.instances(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  contribution_score integer not null default 0 check (contribution_score between 0 and 10000),
  contribution_note text not null default '',
  updated_by uuid not null references auth.users(id) on delete restrict,
  updated_at timestamptz not null default now(),
  unique(instance_id,user_id)
);

create index instance_contributions_rank_idx
  on public.instance_contributions(instance_id, contribution_score desc, user_id);

create table public.instance_reward_rules (
  difficulty smallint primary key check (difficulty between 1 and 10),
  base_world_echoes integer not null check (base_world_echoes >= 0),
  updated_at timestamptz not null default now()
);

insert into public.instance_reward_rules(difficulty,base_world_echoes)
values (1,10),(2,20),(3,30),(4,40),(5,50),(6,60),(7,70),(8,80),(9,90),(10,100)
on conflict (difficulty) do nothing;

create table public.instance_settlements (
  id uuid primary key default gen_random_uuid(),
  instance_id uuid not null unique references public.instances(id) on delete restrict,
  difficulty smallint not null check (difficulty between 1 and 10),
  completion_percent smallint not null check (completion_percent between 0 and 100),
  world_echoes_per_player integer not null check (world_echoes_per_player >= 0),
  world_heart_winner uuid references auth.users(id) on delete set null,
  settled_by uuid not null references auth.users(id) on delete restrict,
  settled_at timestamptz not null default now()
);

alter table public.world_currency_accounts enable row level security;
alter table public.world_currency_transactions enable row level security;
alter table public.instance_contributions enable row level security;
alter table public.instance_reward_rules enable row level security;
alter table public.instance_settlements enable row level security;

revoke all on public.world_currency_accounts, public.world_currency_transactions,
  public.instance_contributions, public.instance_reward_rules, public.instance_settlements
from anon, authenticated;

grant select on public.world_currency_accounts, public.world_currency_transactions to authenticated;
grant select on public.instance_contributions, public.instance_reward_rules, public.instance_settlements to authenticated;

create policy "users read own currency account"
on public.world_currency_accounts for select to authenticated
using (user_id = (select auth.uid()));

create policy "users read own currency history"
on public.world_currency_transactions for select to authenticated
using (user_id = (select auth.uid()));

create policy "instance participants and GMs read contributions"
on public.instance_contributions for select to authenticated
using (
  exists (
    select 1 from public.instances i
    where i.id = instance_id
      and (
        i.gm_id = (select auth.uid())
        or (select private.ir_is_admin())
        or exists (
          select 1 from public.instance_members m
          where m.instance_id = i.id
            and m.user_id = (select auth.uid())
            and m.status = 'approved'
        )
      )
  )
);

create policy "authenticated read reward rules"
on public.instance_reward_rules for select to authenticated
using (true);

create policy "participants and GMs read settlements"
on public.instance_settlements for select to authenticated
using (
  exists (
    select 1 from public.instances i
    where i.id = instance_id
      and (
        i.gm_id = (select auth.uid())
        or (select private.ir_is_admin())
        or exists (
          select 1 from public.instance_members m
          where m.instance_id = i.id
            and m.user_id = (select auth.uid())
            and m.status = 'approved'
        )
      )
  )
);

create or replace function private.ir_set_instance_contribution(
  p_instance_id uuid,
  p_user_id uuid,
  p_score integer,
  p_note text default ''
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
  v_result uuid;
begin
  if v_actor is null then
    raise exception '請先登入。' using errcode='28000';
  end if;
  if p_instance_id is null or p_user_id is null or p_score is null
     or p_score < 0 or p_score > 10000
     or char_length(coalesce(p_note,'')) > 300 then
    raise exception '貢獻分數或備註格式不正確。' using errcode='22023';
  end if;
  select role into v_role from public.profiles where id=v_actor;
  if v_role is null or v_role not in ('gm','admin') then
    raise exception '只有該副本 GM 或一般管理員可以評定貢獻。' using errcode='42501';
  end if;
  select * into v_instance from public.instances where id=p_instance_id for update;
  if not found or v_instance.status <> 'active' then
    raise exception '只能評定進行中副本的貢獻。' using errcode='22023';
  end if;
  if v_instance.gm_id <> v_actor and v_role <> 'admin' then
    raise exception '只有該副本 GM 或一般管理員可以評定貢獻。' using errcode='42501';
  end if;
  if not exists (
    select 1 from public.instance_members
    where instance_id=p_instance_id and user_id=p_user_id and status='approved'
  ) then
    raise exception '該玩家不是此副本的正式參與者。' using errcode='22023';
  end if;

  insert into public.instance_contributions(instance_id,user_id,contribution_score,contribution_note,updated_by,updated_at)
  values(p_instance_id,p_user_id,p_score,btrim(coalesce(p_note,'')),v_actor,now())
  on conflict(instance_id,user_id) do update
  set contribution_score=excluded.contribution_score,
      contribution_note=excluded.contribution_note,
      updated_by=excluded.updated_by,
      updated_at=now()
  returning id into v_result;
  return jsonb_build_object('contribution_id',v_result,'user_id',p_user_id,'score',p_score);
end;
$$;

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

create or replace function public.set_instance_contribution(
  p_instance_id uuid,
  p_user_id uuid,
  p_score integer,
  p_note text default ''
)
returns jsonb
language sql
security definer
set search_path = ''
as $body$
  select private.ir_set_instance_contribution(p_instance_id,p_user_id,p_score,p_note);
$body$;

create or replace function public.settle_instance(
  p_instance_id uuid,
  p_difficulty smallint,
  p_completion_percent smallint
)
returns jsonb
language sql
security definer
set search_path = ''
as $body$
  select private.ir_settle_instance(p_instance_id,p_difficulty,p_completion_percent);
$body$;

revoke all on function private.ir_set_instance_contribution(uuid,uuid,integer,text) from public,anon,authenticated;
revoke all on function private.ir_settle_instance(uuid,smallint,smallint) from public,anon,authenticated;
grant execute on function private.ir_set_instance_contribution(uuid,uuid,integer,text) to authenticated;
grant execute on function private.ir_settle_instance(uuid,smallint,smallint) to authenticated;

revoke all on function public.set_instance_contribution(uuid,uuid,integer,text) from public,anon;
revoke all on function public.settle_instance(uuid,smallint,smallint) from public,anon;
grant execute on function public.set_instance_contribution(uuid,uuid,integer,text) to authenticated;
grant execute on function public.settle_instance(uuid,smallint,smallint) to authenticated;
