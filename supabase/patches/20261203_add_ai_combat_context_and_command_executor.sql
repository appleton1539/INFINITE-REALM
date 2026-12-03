-- AI GM combat context and server-authoritative action execution v1.
create table if not exists private.ai_combat_commands (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  request_id uuid not null,
  encounter_id uuid not null,
  actor_character_id uuid not null,
  result jsonb,
  created_at timestamptz not null default now(),
  unique(user_id,request_id)
);
alter table private.ai_combat_commands enable row level security;
revoke all on private.ai_combat_commands from public,anon,authenticated;

CREATE OR REPLACE FUNCTION private.ir_get_ai_combat_context(p_encounter_id uuid, p_character_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid:=auth.uid();
  v_role text;
  v_enc public.combat_encounters%rowtype;
  v_actor public.characters%rowtype;
  v_part public.combat_participants%rowtype;
  v_pos public.combat_unit_positions%rowtype;
  v_is_gm boolean:=false;
  v_derived jsonb;
  v_context jsonb;
  v_attr jsonb;
  v_mp numeric;
  v_max_mp numeric;
  v_hp numeric;
  v_max_hp numeric;
  v_effects jsonb;
  v_participants jsonb;
  v_spells jsonb;
  v_techniques jsonb;
begin
  if v_user is null then raise exception '請先登入才能讀取 AI 戰鬥上下文。'; end if;
  if p_encounter_id is null or p_character_id is null then raise exception '缺少戰鬥或角色 ID。'; end if;

  select role::text into v_role from public.profiles where id=v_user;
  select * into v_enc from public.combat_encounters where id=p_encounter_id and status='active';
  if not found then raise exception '找不到進行中的戰鬥。'; end if;
  v_is_gm:=v_enc.gm_id=v_user or v_role in ('admin','super_admin');

  select * into v_actor from public.characters where id=p_character_id and status='active';
  if not found then raise exception '找不到有效角色。'; end if;
  if not v_is_gm and v_actor.owner_id is distinct from v_user then
    raise exception '只能讀取自己角色的 AI 戰鬥上下文。';
  end if;
  if v_actor.is_npc and not v_is_gm then raise exception '玩家不能讀取 NPC 的 AI 操作上下文。'; end if;

  select * into v_part from public.combat_participants
  where encounter_id=p_encounter_id and character_id=p_character_id and is_active;
  if not found then raise exception '角色不是此場戰鬥的有效參戰者。'; end if;
  select * into v_pos from public.combat_unit_positions
  where encounter_id=p_encounter_id and character_id=p_character_id;

  v_derived:=coalesce(v_actor.character_data->'derived_stats','{}'::jsonb);
  v_mp:=coalesce(nullif(v_derived->>'current_mp','')::numeric,nullif(v_derived->>'max_mp','')::numeric,nullif(v_derived->'MP'->>'value','')::numeric,0);
  v_max_mp:=coalesce(nullif(v_derived->>'max_mp','')::numeric,nullif(v_derived->'MP'->>'value','')::numeric,v_mp);
  v_hp:=coalesce(nullif(v_derived->>'current_hp','')::numeric,nullif(v_derived->>'hp','')::numeric,nullif(v_derived->'HP'->>'value','')::numeric,0);
  v_max_hp:=coalesce(nullif(v_derived->>'max_hp','')::numeric,nullif(v_derived->'HP'->>'value','')::numeric,v_hp);

  select jsonb_build_object(
    'STR',private.ir_get_effective_character_attribute(p_character_id,'STR'),
    'DEX',private.ir_get_effective_character_attribute(p_character_id,'DEX'),
    'CON',private.ir_get_effective_character_attribute(p_character_id,'CON'),
    'INT',private.ir_get_effective_character_attribute(p_character_id,'INT'),
    'WIS',private.ir_get_effective_character_attribute(p_character_id,'WIS'),
    'CHA',private.ir_get_effective_character_attribute(p_character_id,'CHA'),
    'WIL',private.ir_get_effective_character_attribute(p_character_id,'WIL'),
    'LUK',private.ir_get_effective_character_attribute(p_character_id,'LUK')
  ) into v_attr;

  select coalesce(jsonb_agg(jsonb_build_object(
    'character_id',c.id,
    'name',coalesce(c.character_data->>'cname','未命名角色'),
    'is_npc',c.is_npc,
    'side',cp.side,
    'x',pos.x,'y',pos.y,
    'ap_remaining',case when v_is_gm or c.owner_id=v_user then cp.current_action_points else null end,
    'ap_max',case when v_is_gm or c.owner_id=v_user then cp.max_action_points else null end,
    'is_active_turn',cp.turn_order=v_enc.active_turn_index,
    'is_alive',not coalesce((c.character_data#>>'{derived_stats,dead}')::boolean,false),
    'effects',case when v_is_gm or c.owner_id=v_user then coalesce((
      select jsonb_agg(jsonb_build_object(
        'name',e.effect_name,'type',e.effect_type,'key',e.effect_key,
        'remaining_rounds',e.remaining_rounds,
        'blocked_actions',e.metadata->'blocked_actions'
      ) order by e.created_at)
      from public.character_effects e
      where e.character_id=c.id and e.status='active'
      ),'[]'::jsonb) else '[]'::jsonb end
  ) order by cp.turn_order),'[]'::jsonb)
  into v_participants
  from public.combat_participants cp
  join public.characters c on c.id=cp.character_id
  left join public.combat_unit_positions pos on pos.encounter_id=cp.encounter_id and pos.character_id=cp.character_id
  where cp.encounter_id=p_encounter_id and cp.is_active;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id',s.id,'name',s.name,'attribute',s.attribute,'rank',s.rank,
    'mp_cost',s.mp_cost,'mp_cost_review_required',s.mp_cost_review_required,
    'ap_cost',2,'execution',public.get_skill_context(s.id)
  ) order by s.name),'[]'::jsonb)
  into v_spells
  from public.character_spells cs
  join public.spells s on s.id=cs.spell_id and s.status='published'
  where cs.character_id=p_character_id and cs.status='active';

  select coalesce(jsonb_agg(jsonb_build_object(
    'id',t.id,'name',t.name,'primary_attribute',t.primary_attribute,
    'proficiency',ct.proficiency,'damage_dice',t.damage_dice,'ap_cost',2
  ) order by t.name),'[]'::jsonb)
  into v_techniques
  from public.character_techniques ct
  join public.techniques t on t.id=ct.technique_id and t.status='published'
  where ct.character_id=p_character_id and ct.status='active';

  select coalesce(jsonb_agg(jsonb_build_object(
    'name',e.effect_name,'type',e.effect_type,'key',e.effect_key,
    'remaining_rounds',e.remaining_rounds,'blocked_actions',e.metadata->'blocked_actions'
  ) order by e.created_at),'[]'::jsonb)
  into v_effects
  from public.character_effects e
  where e.character_id=p_character_id and e.status='active';

  return jsonb_build_object(
    'schema_version',1,
    'encounter',jsonb_build_object(
      'id',v_enc.id,'title',v_enc.title,'round',v_enc.round_number,
      'active_turn_index',v_enc.active_turn_index,
      'grid_cell_meters',v_enc.grid_cell_meters,
      'action_points_per_turn',v_enc.action_points_per_turn,
      'map_bounds',jsonb_build_object('min_x',0,'max_x',9,'min_y',0,'max_y',7)
    ),
    'actor',jsonb_build_object(
      'id',v_actor.id,'name',coalesce(v_actor.character_data->>'cname','未命名角色'),
      'is_npc',v_actor.is_npc,'side',v_part.side,
      'is_active_turn',v_part.turn_order=v_enc.active_turn_index,
      'ap_remaining',v_part.current_action_points,'ap_max',v_part.max_action_points,
      'hp',jsonb_build_object('current',v_hp,'max',v_max_hp),
      'mp',jsonb_build_object('current',v_mp,'max',v_max_mp),
      'attributes',v_attr,
      'position',case when v_pos.character_id is null then null else jsonb_build_object('x',v_pos.x,'y',v_pos.y) end,
      'active_effects',v_effects,
      'known_skills',coalesce(v_actor.character_data->'known_skills',v_actor.character_data->'cskills','[]'::jsonb),
      'passives',coalesce(v_actor.character_data->'passives','[]'::jsonb)
    ),
    'participants',v_participants,
    'known_spells',v_spells,
    'known_techniques',v_techniques,
    'action_rules',jsonb_build_object(
      'movement','Euclidean distance in grid cells * grid_cell_meters; AP = max(1,ceil(distance_meters/4)); destination must be empty and inside map bounds.',
      'attack','2 AP; server derives equipment and technique modifiers; no damage is applied by the attack roll RPC.',
      'cast_spell','2 AP in combat; MP cost is read from the published spell; unresolved or variable MP cost spells are rejected.',
      'batch_execution','Actions execute in order in one database transaction; any failure rolls back the entire batch.',
      'server_authoritative',true
    )
  );
end;
$function$
;

revoke all on function private.ir_get_ai_combat_context(uuid,uuid) from public,anon,authenticated;
grant execute on function private.ir_get_ai_combat_context(uuid,uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.get_ai_combat_context(p_encounter_id uuid, p_character_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$
  select private.ir_get_ai_combat_context(p_encounter_id,p_character_id);
$function$
;

revoke all on function public.get_ai_combat_context(uuid,uuid) from public,anon;
grant execute on function public.get_ai_combat_context(uuid,uuid) to authenticated;

CREATE OR REPLACE FUNCTION private.ir_execute_ai_combat_command(p_request_id uuid, p_encounter_id uuid, p_character_id uuid, p_actions jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid:=auth.uid();
  v_role text;
  v_enc public.combat_encounters%rowtype;
  v_actor public.characters%rowtype;
  v_cmd private.ai_combat_commands%rowtype;
  v_action jsonb;
  v_type text;
  v_result jsonb;
  v_results jsonb:='[]'::jsonb;
  v_count integer;
  v_index integer:=0;
begin
  if v_user is null then raise exception '請先登入才能執行 AI 戰鬥指令。'; end if;
  if p_request_id is null or p_encounter_id is null or p_character_id is null then
    raise exception 'AI 指令缺少必要識別碼。';
  end if;
  if jsonb_typeof(p_actions) is distinct from 'array' then raise exception 'AI actions 必須是 JSON 陣列。'; end if;
  v_count:=jsonb_array_length(p_actions);
  if v_count<1 or v_count>5 then raise exception '單次 AI 指令最多只能包含 1 至 5 個動作。'; end if;

  insert into private.ai_combat_commands(user_id,request_id,encounter_id,actor_character_id)
  values(v_user,p_request_id,p_encounter_id,p_character_id)
  on conflict(user_id,request_id) do nothing;
  select * into v_cmd from private.ai_combat_commands
  where user_id=v_user and request_id=p_request_id for update;
  if v_cmd.encounter_id<>p_encounter_id or v_cmd.actor_character_id<>p_character_id then
    raise exception 'request_id 已被其他戰鬥指令使用。';
  end if;
  if v_cmd.result is not null then return v_cmd.result||jsonb_build_object('already_executed',true); end if;

  select role::text into v_role from public.profiles where id=v_user;
  select * into v_enc from public.combat_encounters where id=p_encounter_id and status='active' for update;
  if not found then raise exception '找不到進行中的戰鬥。'; end if;
  select * into v_actor from public.characters where id=p_character_id and status='active' for update;
  if not found then raise exception '找不到有效角色。'; end if;
  if v_actor.is_npc then
    if not (v_enc.gm_id=v_user or v_role in ('admin','super_admin')) then raise exception '只有此場 GM 或管理員能替 NPC 下達 AI 指令。'; end if;
  elsif v_actor.owner_id is distinct from v_user and not (v_enc.gm_id=v_user or v_role in ('admin','super_admin')) then
    raise exception '沒有操作此角色的權限。';
  end if;

  for v_action in select value from jsonb_array_elements(p_actions)
  loop
    v_index:=v_index+1;
    if jsonb_typeof(v_action) is distinct from 'object' then raise exception '第 % 個動作格式必須是物件。',v_index; end if;
    v_type:=v_action->>'type';
    if v_type='move' then
      if jsonb_typeof(v_action->'x') is distinct from 'number'
         or jsonb_typeof(v_action->'y') is distinct from 'number'
         or (v_action->>'x')::numeric<>trunc((v_action->>'x')::numeric)
         or (v_action->>'y')::numeric<>trunc((v_action->>'y')::numeric) then
        raise exception '第 % 個移動動作必須提供整數 x、y 座標。',v_index;
      end if;
      v_result:=private.ir_move_combat_unit(p_encounter_id,p_character_id,(v_action->>'x')::integer,(v_action->>'y')::integer);
    elsif v_type='cast_spell' then
      if nullif(v_action->>'spell_id','') is null then raise exception '第 % 個施法動作缺少 spell_id。',v_index; end if;
      if v_actor.is_npc then
        v_result:=private.ir_cast_npc_combat_spell(p_encounter_id,p_character_id,v_action->>'spell_id',2);
      else
        v_result:=private.cast_character_spell(p_character_id,v_action->>'spell_id',2);
        if v_result->>'encounter_id' is distinct from p_encounter_id::text then raise exception '施法回傳的戰鬥與 AI 指令指定戰鬥不一致，已取消整批動作。'; end if;
      end if;
    elsif v_type='attack' then
      if nullif(v_action->>'target_character_id','') is null or nullif(v_action->>'attribute','') is null then
        raise exception '第 % 個攻擊動作必須提供 target_character_id 與 attribute。',v_index;
      end if;
      v_result:=private.resolve_combat_attack_trusted(
        p_encounter_id,p_character_id,(v_action->>'target_character_id')::uuid,
        v_action->>'attribute',nullif(v_action->>'technique_id',''),
        'fixed','dodge','DEX'
      );
    else
      raise exception '第 % 個動作類型不支援：%',v_index,coalesce(v_type,'(null)');
    end if;
    v_results:=v_results||jsonb_build_array(jsonb_build_object('index',v_index,'type',v_type,'result',v_result));
  end loop;

  v_result:=jsonb_build_object(
    'success',true,'request_id',p_request_id,'encounter_id',p_encounter_id,
    'character_id',p_character_id,'action_count',v_count,'actions',v_results,
    'atomic',true
  );
  update private.ai_combat_commands set result=v_result where id=v_cmd.id;
  return v_result;
end;
$function$
;

revoke all on function private.ir_execute_ai_combat_command(uuid,uuid,uuid,jsonb) from public,anon,authenticated;
grant execute on function private.ir_execute_ai_combat_command(uuid,uuid,uuid,jsonb) to authenticated;

CREATE OR REPLACE FUNCTION public.execute_ai_combat_command(p_request_id uuid, p_encounter_id uuid, p_character_id uuid, p_actions jsonb)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$
  select private.ir_execute_ai_combat_command(p_request_id,p_encounter_id,p_character_id,p_actions);
$function$
;

revoke all on function public.execute_ai_combat_command(uuid,uuid,uuid,jsonb) from public,anon;
grant execute on function public.execute_ai_combat_command(uuid,uuid,uuid,jsonb) to authenticated;
