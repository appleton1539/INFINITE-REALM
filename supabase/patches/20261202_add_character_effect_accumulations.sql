-- 2026-12-02: reusable, server-owned accumulation state for combat effects.
-- This primitive stores stacks and reports threshold transitions. It does not
-- apply the threshold effect; the calling trusted resolver must do that in the
-- same transaction after checking triggered_now=true.

create table if not exists private.character_effect_accumulations (
  id uuid primary key default gen_random_uuid(),
  character_id uuid not null references public.characters(id) on delete cascade,
  source_effect_spec_id uuid not null references public.combat_effect_specs(id) on delete restrict,
  source_cast_log_id uuid not null references public.spell_cast_logs(id) on delete cascade,
  accumulation_key text not null check (accumulation_key ~ '^[a-z][a-z0-9_]{1,63}$'),
  stack_count integer not null default 0 check (stack_count >= 0),
  threshold integer not null check (threshold between 1 and 1000),
  status text not null default 'active' check (status in ('active','triggered','cleared','expired')),
  metadata jsonb not null default '{}'::jsonb check (jsonb_typeof(metadata)='object'),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  triggered_at timestamptz,
  unique (character_id, source_cast_log_id, accumulation_key)
);

create index if not exists idx_character_effect_accumulations_active
  on private.character_effect_accumulations(character_id, status, updated_at desc)
  where status='active';

alter table private.character_effect_accumulations enable row level security;
revoke all on table private.character_effect_accumulations from public, anon, authenticated;

create or replace function private.ir_add_effect_accumulation_stack_trusted(
  p_source_effect_spec_id uuid,
  p_cast_log_id uuid,
  p_target_character_id uuid,
  p_accumulation_key text,
  p_add integer,
  p_threshold integer,
  p_metadata jsonb default '{}'::jsonb
) returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_user uuid := auth.uid();
  v_role text;
  v_spec public.combat_effect_specs%rowtype;
  v_log public.spell_cast_logs%rowtype;
  v_enc public.combat_encounters%rowtype;
  v_row private.character_effect_accumulations%rowtype;
  v_previous integer;
  v_next integer;
  v_triggered_now boolean := false;
begin
  if v_user is null then raise exception '請先登入。'; end if;
  if p_accumulation_key is null or p_accumulation_key !~ '^[a-z][a-z0-9_]{1,63}$' then
    raise exception '累積狀態 key 格式不合法。';
  end if;
  if p_add is null or p_add < 1 or p_add > 100 then
    raise exception '每次累積量必須介於 1 至 100。';
  end if;
  if p_threshold is null or p_threshold < 1 or p_threshold > 1000 then
    raise exception '累積門檻必須介於 1 至 1000。';
  end if;
  if p_metadata is null or jsonb_typeof(p_metadata) is distinct from 'object' then
    raise exception '累積狀態 metadata 必須是 JSON 物件。';
  end if;

  select p.role::text into v_role from public.profiles p where p.id=v_user;
  if coalesce(v_role,'') not in ('gm','admin','super_admin') then
    raise exception '只有 GM 或管理員可以更新戰鬥累積狀態。';
  end if;

  select * into v_spec from public.combat_effect_specs
  where id=p_source_effect_spec_id for share;
  if not found or v_spec.source_kind <> 'spell' then
    raise exception '累積狀態必須綁定有效法術規格。';
  end if;

  select * into v_log from public.spell_cast_logs
  where id=p_cast_log_id for share;
  if not found or v_log.resolution_status <> 'success'
     or v_log.spell_id <> v_spec.source_id or v_log.encounter_id is null then
    raise exception '施法紀錄不存在、未成功或與來源規格不符。';
  end if;

  select * into v_enc from public.combat_encounters
  where id=v_log.encounter_id for update;
  if not found or v_enc.status <> 'active' then
    raise exception '戰鬥不存在或已結束。';
  end if;
  if coalesce(v_role,'') not in ('admin','super_admin') and v_enc.gm_id <> v_user then
    raise exception '只有本場 GM 可以更新累積狀態。';
  end if;
  if not exists (
    select 1 from public.combat_participants cp
    where cp.encounter_id=v_enc.id and cp.character_id=p_target_character_id and cp.is_active
  ) then
    raise exception '累積狀態目標不是本場有效參戰角色。';
  end if;

  insert into private.character_effect_accumulations(
    character_id,source_effect_spec_id,source_cast_log_id,accumulation_key,
    stack_count,threshold,status,metadata,created_by
  ) values (
    p_target_character_id,p_source_effect_spec_id,p_cast_log_id,p_accumulation_key,
    0,p_threshold,'active',p_metadata,v_user
  )
  on conflict (character_id,source_cast_log_id,accumulation_key) do nothing;

  select * into v_row
  from private.character_effect_accumulations
  where character_id=p_target_character_id
    and source_cast_log_id=p_cast_log_id
    and accumulation_key=p_accumulation_key
  for update;

  if v_row.threshold <> p_threshold then
    raise exception '同一累積狀態不可在進行中變更門檻。';
  end if;

  v_previous := v_row.stack_count;
  if v_row.status='active' then
    v_next := least(v_row.threshold,v_previous+p_add);
    v_triggered_now := v_previous < v_row.threshold and v_next >= v_row.threshold;
    update private.character_effect_accumulations
    set stack_count=v_next,
        status=case when v_triggered_now then 'triggered' else 'active' end,
        triggered_at=case when v_triggered_now then now() else triggered_at end,
        metadata=metadata || p_metadata,
        updated_at=now()
    where id=v_row.id
    returning * into v_row;
  else
    v_next := v_row.stack_count;
  end if;

  return jsonb_build_object(
    'success',true,
    'accumulation_id',v_row.id,
    'accumulation_key',v_row.accumulation_key,
    'previous_stacks',v_previous,
    'current_stacks',v_next,
    'threshold',v_row.threshold,
    'status',v_row.status,
    'triggered_now',v_triggered_now
  );
end;
$function$;

revoke all on function private.ir_add_effect_accumulation_stack_trusted(uuid,uuid,uuid,text,integer,integer,jsonb)
  from public, anon, authenticated;

-- Cover all foreign keys used by the accumulation registry.
create index if not exists idx_character_effect_accumulations_source_spec
  on private.character_effect_accumulations(source_effect_spec_id);
create index if not exists idx_character_effect_accumulations_source_cast
  on private.character_effect_accumulations(source_cast_log_id);
create index if not exists idx_character_effect_accumulations_created_by
  on private.character_effect_accumulations(created_by);
