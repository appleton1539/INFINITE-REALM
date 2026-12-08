-- AI-confirmed attacks resolve server-defined weapon/technique damage.
-- Player-owned attack damage is allowed only while the trusted AI command executor
-- sets the transaction-local authorization flag. Direct public damage RPC calls
-- remain GM/admin-only.

do $migration$
declare
  v_def text;
  v_old text;
  v_new text;
  v_sig text;
  v_count integer;
begin
  v_old := 'v_enc.gm_id=v_user or v_role in (''admin'',''super_admin'')';
  v_new := 'v_enc.gm_id=v_user or v_role in (''admin'',''super_admin'') or (coalesce(current_setting(''ir.ai_attack_damage_authorized'',true),''off'')=''on'' and v_log.action_type=''attack'' and exists(select 1 from public.characters c where c.id=v_log.actor_character_id and c.owner_id=v_user))';
  foreach v_sig in array array[
    'private.resolve_combat_damage(uuid,numeric,numeric,text)',
    'private.resolve_combat_damage_roll(uuid,text,integer,numeric,text)',
    'private.resolve_combat_weapon_damage(uuid,uuid,numeric)',
    'private.resolve_combat_technique_damage(uuid,text,numeric)'
  ] loop
    select pg_get_functiondef(v_sig::regprocedure) into v_def;
    v_count := (length(v_def)-length(replace(v_def,v_old,''))) / length(v_old);
    if v_count <> 1 then
      raise exception 'Expected exactly one authorization predicate in %, found %',v_sig,v_count;
    end if;
    execute replace(v_def,v_old,v_new);
  end loop;

  select pg_get_functiondef('private.ir_get_ai_combat_context(uuid,uuid)'::regprocedure) into v_def;
  v_old := '  v_techniques jsonb;';
  v_new := E'  v_techniques jsonb;\n  v_weapons jsonb;';
  if position(v_old in v_def)=0 then raise exception 'AI context declaration anchor missing'; end if;
  v_def := replace(v_def,v_old,v_new);

  v_old := '  return jsonb_build_object(' || chr(10) || '    ''schema_version'',1,';
  v_new := $snippet$
  select coalesce(jsonb_agg(jsonb_build_object(
    'inventory_item_id',ci.id,
    'item_id',i.id,
    'name',i.name,
    'weapon_category',i.weapon_category,
    'damage_dice',i.damage_dice
  ) order by ce.slot,ci.id),'[]'::jsonb)
  into v_weapons
  from public.character_equipment ce
  join public.character_inventory ci
    on ci.id=ce.inventory_item_id
   and ci.character_id=ce.character_id
   and ci.status='active'
  join public.items i
    on i.id=ci.item_id
   and i.status='published'
   and i.weapon_category is not null
  where ce.character_id=p_character_id;

  return jsonb_build_object(
    'schema_version',1,
$snippet$;
  if position(v_old in v_def)=0 then raise exception 'AI context return anchor missing'; end if;
  v_def := replace(v_def,v_old,v_new);
  v_old := '''active_effects'',v_effects,';
  v_new := E'''active_effects'',v_effects,\n      ''equipped_weapons'',v_weapons,';
  if position(v_old in v_def)=0 then raise exception 'AI context actor weapon anchor missing'; end if;
  v_def := replace(v_def,v_old,v_new);
  execute v_def;

  select pg_get_functiondef('private.ir_execute_ai_combat_command(uuid,uuid,uuid,jsonb)'::regprocedure) into v_def;
  v_old := '  v_index integer:=0;';
  v_new := E'  v_index integer:=0;\n  v_damage_result jsonb;\n  v_weapon_snapshot jsonb;\n  v_weapon_count integer;\n  v_weapon_id uuid;\n  v_tech_damage_dice text;\n  v_previous_damage_flag text;';
  if position(v_old in v_def)=0 then raise exception 'AI executor declaration anchor missing'; end if;
  v_def := replace(v_def,v_old,v_new);

  v_old := $old$
      v_result:=private.resolve_combat_attack_trusted(
        p_encounter_id,p_character_id,(v_action->>'target_character_id')::uuid,
        v_action->>'attribute',nullif(v_action->>'technique_id',''),
        'fixed','dodge','DEX'
      );
$old$;
  v_new := $new$
      if v_action ? 'weapon_inventory_item_id' and v_action ? 'technique_id' then
        raise exception '攻擊不可同時指定戰技與武器傷害來源。';
      end if;
      v_result:=private.resolve_combat_attack_trusted(
        p_encounter_id,p_character_id,(v_action->>'target_character_id')::uuid,
        v_action->>'attribute',nullif(v_action->>'technique_id',''),
        'fixed','dodge','DEX'
      );
      if v_result->>'hit'='true' and v_result ? 'action_log_id' then
        v_previous_damage_flag:=current_setting('ir.ai_attack_damage_authorized',true);
        perform set_config('ir.ai_attack_damage_authorized','on',true);
        if nullif(v_action->>'technique_id','') is not null then
          select t.damage_dice into v_tech_damage_dice
          from public.techniques t
          where t.id=v_action->>'technique_id' and t.status='published';
          if coalesce(v_tech_damage_dice,'') ~* '^(100|[1-9][0-9]?)D(1000|[1-9][0-9]{0,2})$' then
            v_damage_result:=private.resolve_combat_technique_damage(
              (v_result->>'action_log_id')::uuid,
              v_action->>'technique_id',
              0
            );
          else
            v_damage_result:=jsonb_build_object(
              'success',true,'damage_applied',false,'damage_pending',true,
              'reason','technique_requires_non_damage_effect_resolution'
            );
          end if;
        else
          select coalesce(l.roll_data->'weapon_snapshot','[]'::jsonb)
          into v_weapon_snapshot
          from public.combat_action_logs l
          where l.id=(v_result->>'action_log_id')::uuid;
          v_weapon_count:=jsonb_array_length(coalesce(v_weapon_snapshot,'[]'::jsonb));
          v_weapon_id:=null;
          if nullif(v_action->>'weapon_inventory_item_id','') is not null then
            v_weapon_id:=(v_action->>'weapon_inventory_item_id')::uuid;
          elsif v_weapon_count=1 then
            v_weapon_id:=(v_weapon_snapshot->0->>'inventory_item_id')::uuid;
          end if;
          if v_weapon_id is not null then
            v_damage_result:=private.resolve_combat_weapon_damage(
              (v_result->>'action_log_id')::uuid,
              v_weapon_id,
              0
            );
          else
            v_damage_result:=jsonb_build_object(
              'success',true,'damage_applied',false,'damage_pending',true,
              'reason',case when v_weapon_count>1 then 'weapon_selection_required'
                            else 'no_equipped_weapon_or_unarmed_damage_rule' end,
              'equipped_weapon_count',v_weapon_count
            );
          end if;
        end if;
        perform set_config('ir.ai_attack_damage_authorized',coalesce(v_previous_damage_flag,'off'),true);
        v_result:=v_result||jsonb_build_object('damage_resolution',v_damage_result);
      end if;
$old$;
  if position(v_old in v_def)=0 then raise exception 'AI executor attack branch anchor missing'; end if;
  v_def := replace(v_def,v_old,v_new);
  execute v_def;
end
$migration$;
