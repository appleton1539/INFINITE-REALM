-- 2026-12-03: route combat attribute reads through the canonical temporary
-- attribute aggregator. Existing combat authorization, AP, technique, weapon,
-- armor, and action-restriction logic is preserved.
-- This patch is intentionally fail-closed: each expected source fragment must
-- exist before the corresponding function is replaced.

do $$
declare
 d text;
 old text;
 new text;
begin
 -- Base attack resolution: attacker attribute and active defender attribute.
 select pg_get_functiondef(p.oid) into d
 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='private' and p.proname='resolve_combat_attack'
   and pg_get_function_identity_arguments(p.oid) like 'p_encounter_id uuid, p_actor_character_id uuid, p_target_character_id uuid,%';
 old:='select character_data into v_actor_data from public.characters where id=p_actor_character_id;v_attrs:=v_actor_data->''attributes'';'||E'\n'||' if jsonb_typeof(v_attrs->p_attack_attribute)=''object'' then v_attr:=(v_attrs->p_attack_attribute->>''value'')::numeric;else v_attr:=(v_attrs->>p_attack_attribute)::numeric;end if;';
 new:='v_attr:=private.ir_get_effective_character_attribute(p_actor_character_id,p_attack_attribute);';
 if d is null or position(old in d)=0 then raise exception 'resolve_combat_attack attacker source fragment missing'; end if;
 d:=replace(d,old,new);
 old:='select character_data into v_target_data from public.characters where id=p_target_character_id;v_attrs:=v_target_data->''attributes'';'||E'\n'||'  if jsonb_typeof(v_attrs->p_defense_attribute)=''object'' then v_def_attr:=(v_attrs->p_defense_attribute->>''value'')::numeric;else v_def_attr:=(v_attrs->>p_defense_attribute)::numeric;end if;';
 new:='v_def_attr:=private.ir_get_effective_character_attribute(p_target_character_id,p_defense_attribute);';
 if position(old in d)=0 then raise exception 'resolve_combat_attack defender source fragment missing'; end if;
 execute replace(d,old,new);

 -- Trusted attack wrapper: actor attribute and target DEX.
 select pg_get_functiondef(p.oid) into d from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='private' and p.proname='resolve_combat_attack_trusted';
 old:='v_attrs:=v_actor_data->''attributes'';'||E'\n'||' if jsonb_typeof(v_attrs->p_attack_attribute)=''object'' then'||E'\n'||'  v_attack_attr:=(v_attrs->p_attack_attribute->>''value'')::numeric;'||E'\n'||' else'||E'\n'||'  v_attack_attr:=(v_attrs->>p_attack_attribute)::numeric;'||E'\n'||' end if;';
 new:='v_attack_attr:=private.ir_get_effective_character_attribute(p_actor_character_id,p_attack_attribute);';
 if d is null or position(old in d)=0 then raise exception 'trusted attack actor source fragment missing'; end if;
 d:=replace(d,old,new);
 old:='v_attrs:=v_target_data->''attributes'';'||E'\n'||' if jsonb_typeof(v_attrs->''DEX'')=''object'' then'||E'\n'||'  v_target_dex:=(v_attrs->''DEX''->>''value'')::numeric;'||E'\n'||' else'||E'\n'||'  v_target_dex:=(v_attrs->>''DEX'')::numeric;'||E'\n'||' end if;';
 new:='v_target_dex:=private.ir_get_effective_character_attribute(p_target_character_id,''DEX'');';
 if position(old in d)=0 then raise exception 'trusted attack target source fragment missing'; end if;
 execute replace(d,old,new);

 -- Base counterattack.
 select pg_get_functiondef(p.oid) into d from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='private' and p.proname='resolve_combat_counter_attack';
 old:='select character_data into v_actor_data from public.characters where id=v_counterer.character_id;'||E'\n'||' v_attrs:=v_actor_data->''attributes'';'||E'\n'||' if jsonb_typeof(v_attrs->p_attack_attribute)=''object'' then v_attr:=(v_attrs->p_attack_attribute->>''value'')::numeric;'||E'\n'||' else v_attr:=(v_attrs->>p_attack_attribute)::numeric; end if;';
 new:='v_attr:=private.ir_get_effective_character_attribute(v_counterer.character_id,p_attack_attribute);';
 if d is null or position(old in d)=0 then raise exception 'counterattack source fragment missing'; end if;
 execute replace(d,old,new);

 -- Trusted counterattack: counterer attribute and original attacker's DEX.
 select pg_get_functiondef(p.oid) into d from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='private' and p.proname='resolve_combat_counter_attack_trusted';
 old:='v_attrs:=v_data->''attributes'';'||E'\n'||' if jsonb_typeof(v_attrs->p_attack_attribute)=''object'' then'||E'\n'||'  v_attr:=(v_attrs->p_attack_attribute->>''value'')::numeric;'||E'\n'||' else'||E'\n'||'  v_attr:=(v_attrs->>p_attack_attribute)::numeric;'||E'\n'||' end if;';
 new:='v_attr:=private.ir_get_effective_character_attribute(v_counterer.character_id,p_attack_attribute);';
 if d is null or position(old in d)=0 then raise exception 'trusted counterer source fragment missing'; end if;
 d:=replace(d,old,new);
 old:='v_attrs:=v_target_data->''attributes'';'||E'\n'||' if jsonb_typeof(v_attrs->''DEX'')=''object'' then'||E'\n'||'  v_target_dex:=(v_attrs->''DEX''->>''value'')::numeric;'||E'\n'||' else'||E'\n'||'  v_target_dex:=(v_attrs->>''DEX'')::numeric;'||E'\n'||' end if;';
 new:='v_target_dex:=private.ir_get_effective_character_attribute(v_origin.actor_character_id,''DEX'');';
 if position(old in d)=0 then raise exception 'trusted counter target source fragment missing'; end if;
 execute replace(d,old,new);

 -- Player active defense response.
 select pg_get_functiondef(p.oid) into d from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='private' and p.proname='resolve_combat_player_defense';
 old:='v_attrs:=v_data->''attributes'';'||E'\n'||' if jsonb_typeof(v_attrs->p_defense_attribute)=''object'' then v_attr:=(v_attrs->p_defense_attribute->>''value'')::numeric;'||E'\n'||' else v_attr:=(v_attrs->>p_defense_attribute)::numeric; end if;';
 new:='v_attr:=private.ir_get_effective_character_attribute(v_req.defender_character_id,p_defense_attribute);';
 if d is null or position(old in d)=0 then raise exception 'player defense source fragment missing'; end if;
 execute replace(d,old,new);

 -- Player-versus-player attack.
 select pg_get_functiondef(p.oid) into d from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='private' and p.proname='submit_combat_pvp_attack';
 old:='select character_data into v_actor_data from public.characters where id=p_actor_character_id;'||E'\n'||' v_attrs:=v_actor_data->''attributes'';'||E'\n'||' if jsonb_typeof(v_attrs->p_attack_attribute)=''object'' then v_attr:=(v_attrs->p_attack_attribute->>''value'')::numeric;'||E'\n'||' else v_attr:=(v_attrs->>p_attack_attribute)::numeric; end if;';
 new:='v_attr:=private.ir_get_effective_character_attribute(p_actor_character_id,p_attack_attribute);';
 if d is null or position(old in d)=0 then raise exception 'PvP attack source fragment missing'; end if;
 execute replace(d,old,new);
end $$;
