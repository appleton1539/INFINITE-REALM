-- Summon NPC template cloning and public-profile isolation.
alter table private.summoned_entities
  add column if not exists spawn_index integer not null default 1;

create index if not exists summoned_entities_spawn_lookup_idx
  on private.summoned_entities(source_effect_id, component_key, spawn_index, status);

CREATE OR REPLACE FUNCTION private.ir_sync_character_public_profile()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if new.status='active' and coalesce(new.is_npc,false) is false then
    insert into public.character_public_profiles(character_id,portrait_path)
    values(new.id,new.portrait_path)
    on conflict(character_id) do update set portrait_path=excluded.portrait_path;
  else
    delete from public.character_public_profiles where character_id=new.id;
  end if;
  return new;
end;
$function$


drop trigger if exists ir_character_public_profile_sync on public.characters;
create trigger ir_character_public_profile_sync
after insert or update of status, portrait_path, is_npc on public.characters
for each row execute function private.ir_sync_character_public_profile();

CREATE OR REPLACE FUNCTION private.ir_create_summoned_npc_from_template(p_source_effect_id uuid, p_template_entry_id uuid, p_component_key text, p_spawn_index integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid:=auth.uid();
  v_role text;
  v_effect public.character_effects%rowtype;
  v_cast public.spell_cast_logs%rowtype;
  v_spec public.combat_effect_specs%rowtype;
  v_enc public.combat_encounters%rowtype;
  v_template public.entries%rowtype;
  v_version public.entry_versions%rowtype;
  v_component jsonb;
  v_runtime jsonb;
  v_npc_template jsonb;
  v_character_data jsonb;
  v_attributes jsonb;
  v_attribute text;
  v_side text;
  v_max_summons integer;
  v_existing private.summoned_entities%rowtype;
  v_new_entry_id uuid;
  v_new_character_id uuid;
  v_new_version_id uuid;
  v_summon_result jsonb;
  v_name text;
  v_slug text;
begin
  if v_user is null then raise exception '請先登入。'; end if;
  if p_source_effect_id is null or p_template_entry_id is null
     or nullif(btrim(p_component_key),'') is null
     or p_spawn_index is null or p_spawn_index<1 then
    raise exception '召喚 NPC 參數不完整。';
  end if;

  select role::text into v_role from public.profiles where id=v_user;

  select * into v_effect
  from public.character_effects
  where id=p_source_effect_id
  for update;

  if not found or v_effect.status<>'active' or v_effect.effect_type<>'summon' then
    raise exception '召喚效果不存在、已結束或類型不正確。';
  end if;
  if v_effect.source_cast_log_id is null
     or v_effect.source_effect_spec_id is null
     or v_effect.source_character_id is null then
    raise exception '召喚效果缺少來源施法、規格或召喚者關聯。';
  end if;

  select * into v_cast
  from public.spell_cast_logs
  where id=v_effect.source_cast_log_id
  for update;
  if not found or v_cast.resolution_status<>'success'
     or v_cast.character_id<>v_effect.source_character_id then
    raise exception '來源施法紀錄未成功或召喚者不符。';
  end if;

  select * into v_spec
  from public.combat_effect_specs
  where id=v_effect.source_effect_spec_id;
  if not found or v_spec.source_kind<>'spell'
     or v_spec.implementation_status<>'implemented'
     or coalesce((v_spec.mechanics->>'execution_allowed')::boolean,false) is not true
     or jsonb_typeof(v_spec.mechanics->'missing_fields') is distinct from 'array'
     or jsonb_array_length(v_spec.mechanics->'missing_fields')<>0 then
    raise exception '召喚技能規格尚未通過執行審核。';
  end if;

  select e.value into v_component
  from jsonb_array_elements(coalesce(v_spec.mechanics->'effect_components','[]'::jsonb)) e(value)
  where e.value->>'component_key'=p_component_key
  limit 1;
  if v_component is null
     or coalesce(v_component#>>'{runtime,effect_type}',v_component->>'effect_type')<>'summon'
     or coalesce(v_component->>'effect_key',v_component#>>'{runtime,effect_key}') is distinct from 'summon' then
    raise exception '技能規格中找不到對應的 summon 元件。';
  end if;

  v_runtime:=coalesce(v_component->'runtime','{}'::jsonb);
  if v_runtime->>'source_id' is distinct from v_spec.source_id
     or v_runtime->>'template_entry_id' is distinct from p_template_entry_id::text then
    raise exception '召喚元件來源或指定 NPC 模板不符。';
  end if;

  if jsonb_typeof(v_runtime->'max_summons') is distinct from 'number'
     or (v_runtime->>'max_summons')::numeric<>trunc((v_runtime->>'max_summons')::numeric)
     or (v_runtime->>'max_summons')::integer not between 1 and 20 then
    raise exception '召喚元件必須明確設定 1 至 20 的 max_summons。';
  end if;
  v_max_summons:=(v_runtime->>'max_summons')::integer;
  if p_spawn_index>v_max_summons then raise exception '召喚數量超過技能規格上限。'; end if;

  v_side:=v_runtime->>'side';
  if v_side is null or v_side not in ('ally','enemy','neutral') then
    raise exception '召喚元件必須明確設定 ally、enemy 或 neutral 陣營。';
  end if;

  if jsonb_typeof(v_cast.spell_spec_snapshot) is distinct from 'object'
     or v_cast.spell_spec_snapshot->>'source_effect_spec_id' is distinct from v_spec.id::text
     or v_cast.spell_spec_snapshot->>'source_id' is distinct from v_spec.source_id
     or v_cast.spell_spec_snapshot->>'rule_version' is distinct from v_spec.rule_version::text
     or v_cast.spell_spec_snapshot->'mechanics' is distinct from v_spec.mechanics then
    raise exception '施法時技能快照與目前召喚規格不一致。';
  end if;

  select * into v_enc
  from public.combat_encounters
  where id=v_cast.encounter_id
  for update;
  if not found or v_enc.status<>'active'
     or not (v_enc.gm_id=v_user or v_role in ('admin','super_admin')) then
    raise exception '只有該場戰鬥 GM 或管理員能建立召喚 NPC。';
  end if;

  if v_effect.character_id<>v_effect.source_character_id
     or not exists (
       select 1 from public.combat_participants cp
       where cp.encounter_id=v_enc.id
         and cp.character_id=v_effect.source_character_id
         and cp.is_active
     ) then
    raise exception '召喚者必須是目前戰鬥中的有效參戰角色。';
  end if;

  select * into v_existing
  from private.summoned_entities
  where source_effect_id=p_source_effect_id
    and component_key=p_component_key
    and spawn_index=p_spawn_index
  limit 1;
  if found then
    return jsonb_build_object(
      'success',true,'already_applied',true,
      'summon_id',v_existing.id,
      'summoned_character_id',v_existing.summoned_character_id,
      'spawn_index',v_existing.spawn_index,
      'status',v_existing.status
    );
  end if;

  select * into v_template
  from public.entries
  where id=p_template_entry_id and category='npcs';
  if not found then raise exception '找不到指定 NPC 模板，或模板分類不是 NPC。'; end if;

  select * into v_version
  from public.entry_versions
  where entry_id=v_template.id and status='published'
  order by published_at desc nulls last,created_at desc
  limit 1;
  if not found then raise exception 'NPC 模板尚未發布，不能用於召喚。'; end if;

  v_npc_template:=v_version.structured_data->'npc_template';
  if jsonb_typeof(v_npc_template) is distinct from 'object'
     or v_npc_template->>'version' is distinct from '1'
     or jsonb_typeof(v_npc_template->'character_data') is distinct from 'object' then
    raise exception 'NPC 模板格式不符，必須使用 npc_template v1。';
  end if;

  v_character_data:=v_npc_template->'character_data';
  v_name:=nullif(btrim(v_character_data->>'cname'),'');
  if v_name is null then raise exception 'NPC 模板缺少 cname。'; end if;
  v_attributes:=v_character_data->'attributes';
  if jsonb_typeof(v_attributes) is distinct from 'object' then
    raise exception 'NPC 模板缺少 attributes 物件。';
  end if;

  foreach v_attribute in array array['STR','DEX','CON','INT','WIS','CHA','WIL','LUK'] loop
    if jsonb_typeof(v_attributes->v_attribute) is distinct from 'number'
       or (v_attributes->>v_attribute)::numeric<1
       or (v_attributes->>v_attribute)::numeric>100 then
      raise exception 'NPC 模板屬性 % 必須是 1 至 100 的數字。',v_attribute;
    end if;
  end loop;

  if coalesce((v_character_data#>>'{derived_stats,dead}')::boolean,false) then
    raise exception 'NPC 模板不得以死亡狀態建立召喚物。';
  end if;

  v_character_data:=v_character_data
    || jsonb_build_object(
      'is_npc',true,
      'npc_template_source_entry_id',v_template.id,
      'summon_origin',jsonb_build_object(
        'source_effect_id',p_source_effect_id,
        'source_cast_log_id',v_cast.id,
        'source_effect_spec_id',v_spec.id,
        'component_key',p_component_key,
        'spawn_index',p_spawn_index
      )
    );
  v_character_data:=jsonb_set(
    v_character_data,
    '{derived_stats}',
    (coalesce(v_character_data->'derived_stats','{}'::jsonb)-'dead'-'incapacitated'-'death_threshold')
      || jsonb_build_object('dead',false,'incapacitated',false),
    true
  );
  if jsonb_typeof(v_character_data->'known_skills') is distinct from 'array' then
    v_character_data:=jsonb_set(v_character_data,'{known_skills}','[]'::jsonb,true);
  end if;
  if jsonb_typeof(v_character_data->'spells') is distinct from 'array' then
    v_character_data:=jsonb_set(v_character_data,'{spells}','[]'::jsonb,true);
  end if;
  if jsonb_typeof(v_character_data->'passives') is distinct from 'array' then
    v_character_data:=jsonb_set(v_character_data,'{passives}','[]'::jsonb,true);
  end if;
  if jsonb_typeof(v_character_data->'known_techniques') is distinct from 'array' then
    v_character_data:=jsonb_set(v_character_data,'{known_techniques}','[]'::jsonb,true);
  end if;

  v_slug:='summoned-'||gen_random_uuid()::text;
  insert into public.entries(category,slug,title,summary,tags,created_by)
  values('npcs'::public.ir_category,v_slug,v_name,
    coalesce(v_character_data->>'cclass','召喚 NPC'),
    array['summoned','internal']::text[],v_user)
  returning id into v_new_entry_id;

  insert into public.entry_versions(
    entry_id,version_label,status,content_md,structured_data,
    created_by,change_summary
  )
  values(
    v_new_entry_id,'v1','draft'::public.ir_status,
    coalesce(v_version.content_md,''),
    jsonb_build_object(
      'npc_template',v_npc_template,
      'spawn_record',jsonb_build_object(
        'template_entry_id',v_template.id,
        'source_effect_id',p_source_effect_id,
        'source_cast_log_id',v_cast.id,
        'component_key',p_component_key,
        'spawn_index',p_spawn_index
      )
    ),
    v_user,'由已發布 NPC 模板建立的戰鬥召喚實體'
  ) returning id into v_new_version_id;

  insert into public.characters(
    owner_id,source_entry_id,status,character_data,portrait_path,
    approved_at,approved_by,is_npc
  )
  values(
    null,v_new_entry_id,'active'::public.ir_character_status,
    v_character_data,null,null,null,true
  )
  returning id into v_new_character_id;

  v_summon_result:=private.ir_register_summoned_npc(
    p_source_effect_id,v_new_character_id,v_side,p_component_key
  );

  update private.summoned_entities
  set spawn_index=p_spawn_index
  where id=(v_summon_result->>'summon_id')::uuid;

  return jsonb_build_object(
    'success',true,
    'already_applied',false,
    'summon_id',v_summon_result->>'summon_id',
    'summoned_character_id',v_new_character_id,
    'encounter_id',v_enc.id,
    'side',v_side,
    'spawn_index',p_spawn_index,
    'turn_order',v_summon_result->'turn_order',
    'action_points',v_summon_result->'action_points',
    'template_entry_id',v_template.id,
    'template_name',v_template.title
  );
end;
$function$


revoke all on function private.ir_create_summoned_npc_from_template(uuid,uuid,text,integer) from public, anon, authenticated;
grant execute on function private.ir_create_summoned_npc_from_template(uuid,uuid,text,integer) to authenticated;
