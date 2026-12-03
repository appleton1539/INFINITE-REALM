-- Summon lifecycle registry and trusted NPC combat registration.
-- NPC creation itself remains a separate executor; this function registers a
-- pre-created ownerless NPC into the active encounter and binds it to an effect.

create table if not exists private.summoned_entities (
  id uuid primary key default gen_random_uuid(),
  source_effect_id uuid not null references public.character_effects(id) on delete restrict,
  source_cast_log_id uuid not null references public.spell_cast_logs(id) on delete restrict,
  source_effect_spec_id uuid not null references public.combat_effect_specs(id) on delete restrict,
  source_character_id uuid not null references public.characters(id) on delete restrict,
  summoned_character_id uuid not null references public.characters(id) on delete restrict,
  encounter_id uuid not null references public.combat_encounters(id) on delete restrict,
  component_key text not null,
  side text not null check (side in ('ally','enemy','neutral')),
  status text not null default 'active' check (status in ('active','dismissed','dead')),
  created_at timestamptz not null default now(),
  dismissed_at timestamptz,
  unique(source_effect_id,summoned_character_id),
  unique(encounter_id,summoned_character_id)
);

alter table private.summoned_entities enable row level security;
revoke all on table private.summoned_entities from public, anon, authenticated;
grant select,insert,update on table private.summoned_entities to postgres;

create index if not exists summoned_entities_source_effect_idx
  on private.summoned_entities(source_effect_id,status);
create index if not exists summoned_entities_summoner_idx
  on private.summoned_entities(source_character_id,encounter_id,status);

create or replace function private.ir_register_summoned_npc(
  p_source_effect_id uuid,p_summoned_character_id uuid,p_side text,p_component_key text
)
returns jsonb language plpgsql security definer set search_path=''
as $function$
declare
  v_user uuid:=auth.uid(); v_role text;
  v_effect public.character_effects%rowtype;
  v_cast public.spell_cast_logs%rowtype;
  v_spec public.combat_effect_specs%rowtype;
  v_enc public.combat_encounters%rowtype;
  v_npc public.characters%rowtype;
  v_component jsonb; v_turn integer; v_existing uuid;
begin
  if v_user is null then raise exception '請先登入。'; end if;
  if p_source_effect_id is null or p_summoned_character_id is null
     or p_side is null or p_side not in ('ally','enemy','neutral')
     or nullif(btrim(p_component_key),'') is null then raise exception '召喚物登記參數不完整。'; end if;
  select role::text into v_role from public.profiles where id=v_user;
  select * into v_effect from public.character_effects where id=p_source_effect_id for update;
  if not found or v_effect.status<>'active'
     or not (v_effect.effect_type='summon' or exists(select 1 from public.combat_effect_definitions d where d.effect_key=v_effect.effect_key and d.effect_family='summon')) then
    raise exception '召喚效果不存在、已結束或不是召喚效果。';
  end if;
  if v_effect.source_cast_log_id is null or v_effect.source_effect_spec_id is null or v_effect.source_character_id is null then
    raise exception '召喚效果缺少來源施法、規格或召喚者關聯。';
  end if;
  select * into v_cast from public.spell_cast_logs where id=v_effect.source_cast_log_id for update;
  if not found or v_cast.resolution_status<>'success' or v_cast.character_id<>v_effect.source_character_id then
    raise exception '來源施法紀錄未成功或召喚者不符。';
  end if;
  select * into v_spec from public.combat_effect_specs where id=v_effect.source_effect_spec_id;
  if not found or v_spec.source_kind<>'spell' or v_spec.implementation_status<>'implemented'
     or coalesce((v_spec.mechanics->>'execution_allowed')::boolean,false) is not true
     or jsonb_typeof(v_spec.mechanics->'missing_fields') is distinct from 'array'
     or jsonb_array_length(v_spec.mechanics->'missing_fields')<>0 then
    raise exception '召喚技能規格尚未通過執行審核。';
  end if;
  select e.value into v_component
  from jsonb_array_elements(coalesce(v_spec.mechanics->'effect_components','[]'::jsonb)) e(value)
  where e.value->>'component_key'=p_component_key
    and coalesce(e.value#>>'{runtime,effect_type}',e.value->>'effect_type')='summon' limit 1;
  if v_component is null or v_component#>>'{runtime,source_id}' is distinct from v_spec.source_id then
    raise exception '技能規格中找不到對應召喚元件。';
  end if;
  if jsonb_typeof(v_cast.spell_spec_snapshot) is distinct from 'object'
     or v_cast.spell_spec_snapshot->>'source_effect_spec_id' is distinct from v_spec.id::text
     or v_cast.spell_spec_snapshot->>'source_id' is distinct from v_spec.source_id
     or v_cast.spell_spec_snapshot->>'rule_version' is distinct from v_spec.rule_version::text
     or v_cast.spell_spec_snapshot->'mechanics' is distinct from v_spec.mechanics then
    raise exception '施法時技能快照與目前召喚規格不一致。';
  end if;
  select * into v_enc from public.combat_encounters where id=v_cast.encounter_id for update;
  if not found or v_enc.status<>'active' or not (v_enc.gm_id=v_user or v_role in ('admin','super_admin')) then
    raise exception '只有該場戰鬥 GM 或管理員能登記召喚物。';
  end if;
  if not exists(select 1 from public.combat_participants cp where cp.encounter_id=v_enc.id and cp.character_id=v_effect.source_character_id and cp.is_active) then
    raise exception '召喚者不在目前戰鬥中。';
  end if;
  select * into v_npc from public.characters where id=p_summoned_character_id for update;
  if not found or v_npc.is_npc is not true or v_npc.owner_id is not null or v_npc.status<>'active'
     or coalesce((v_npc.character_data#>>'{derived_stats,dead}')::boolean,false) then
    raise exception '目標必須是有效、存活且無玩家擁有者的 NPC 角色。';
  end if;
  select id into v_existing from private.summoned_entities
  where source_effect_id=p_source_effect_id and summoned_character_id=p_summoned_character_id;
  if v_existing is not null then
    return jsonb_build_object('success',true,'already_registered',true,'summon_id',v_existing,'summoned_character_id',p_summoned_character_id);
  end if;
  if exists(select 1 from public.combat_participants where encounter_id=v_enc.id and character_id=p_summoned_character_id) then
    raise exception '此 NPC 已經在這場戰鬥中，不能重複加入。';
  end if;
  select coalesce(max(turn_order),0)+1 into v_turn from public.combat_participants where encounter_id=v_enc.id;
  insert into public.combat_participants(encounter_id,character_id,side,turn_order,is_active,max_action_points,current_action_points)
  values(v_enc.id,p_summoned_character_id,p_side,v_turn,true,v_enc.action_points_per_turn,v_enc.action_points_per_turn);
  insert into private.summoned_entities(source_effect_id,source_cast_log_id,source_effect_spec_id,source_character_id,summoned_character_id,encounter_id,component_key,side)
  values(p_source_effect_id,v_cast.id,v_spec.id,v_effect.source_character_id,p_summoned_character_id,v_enc.id,p_component_key,p_side)
  returning id into v_existing;
  update public.character_effects set metadata=jsonb_set(coalesce(metadata,'{}'::jsonb),'{summoned_character_ids}',
    (select coalesce(jsonb_agg(to_jsonb(x.character_id::text)),'[]'::jsonb) from (
      select se.summoned_character_id as character_id from private.summoned_entities se
      where se.source_effect_id=p_source_effect_id and se.status='active' order by se.created_at,se.id
    ) x),true),updated_at=now()
  where id=p_source_effect_id;
  return jsonb_build_object('success',true,'already_registered',false,'summon_id',v_existing,
    'summoned_character_id',p_summoned_character_id,'encounter_id',v_enc.id,'side',p_side,
    'turn_order',v_turn,'action_points',v_enc.action_points_per_turn);
end;
$function$;

revoke all on function private.ir_register_summoned_npc(uuid,uuid,text,text) from public,anon,authenticated;

create or replace function private.ir_mark_summoned_npcs_dismissed()
returns trigger language plpgsql security definer set search_path=''
as $function$
begin
  if old.status='active' and new.status in ('expired','cancelled') then
    update private.summoned_entities set status='dismissed',dismissed_at=now()
    where source_effect_id=old.id and status='active';
  end if;
  return new;
end;
$function$;
revoke all on function private.ir_mark_summoned_npcs_dismissed() from public,anon,authenticated;
drop trigger if exists trg_ir_mark_summoned_npcs_dismissed on public.character_effects;
create trigger trg_ir_mark_summoned_npcs_dismissed
after update of status on public.character_effects
for each row when (old.status='active' and new.status in ('expired','cancelled'))
execute function private.ir_mark_summoned_npcs_dismissed();
