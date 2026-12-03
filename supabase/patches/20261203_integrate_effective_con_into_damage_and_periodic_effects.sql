-- 2026-12-03: integrate effective CON into DOT/HOT tick and remaining
-- legacy damage/death-threshold entry points. This preserves existing tick
-- timing, shield order, HP updates, death events and GM authorization.

do $$
declare d text; old text; new text;
begin
 select pg_get_functiondef('private.ir_tick_encounter_effects_trusted(uuid,text)'::regprocedure) into d;
 old:='v_con := greatest(1,coalesce('||E'\n'||'      (v_character.character_data#>>''{attributes,CON,value}'')::numeric,'||E'\n'||'      (v_character.character_data#>>''{attributes,CON}'')::numeric,10'||E'\n'||'    ));';
 new:='v_con:=greatest(1,private.ir_get_effective_character_attribute(v_effect.character_id,''CON''));';
 if position(old in d)=0 then raise exception 'encounter tick CON source fragment missing'; end if;
 execute replace(d,old,new);

 select pg_get_functiondef('private.tick_character_effect(uuid,integer)'::regprocedure) into d;
 old:='v_con:=greatest(1,coalesce((v_data#>>''{attributes,CON,value}'')::numeric,(v_data#>>''{attributes,CON}'')::numeric,10));';
 new:='v_con:=greatest(1,private.ir_get_effective_character_attribute(v_effect.character_id,''CON''));';
 if position(old in d)=0 then raise exception 'legacy tick CON source fragment missing'; end if;
 execute replace(d,old,new);

 select pg_get_functiondef('private.resolve_combat_damage(uuid,numeric,numeric,text)'::regprocedure) into d;
 old:='v_con := greatest(1, coalesce('||E'\n'||'    (v_target_data #>> ''{attributes,CON,value}'')::numeric,'||E'\n'||'    (v_target_data #>> ''{attributes,CON}'')::numeric,'||E'\n'||'    10'||E'\n'||'  ));';
 new:='v_con:=greatest(1,private.ir_get_effective_character_attribute(v_log.target_character_id,''CON''));';
 if position(old in d)=0 then raise exception 'standard damage CON source fragment missing'; end if;
 execute replace(d,old,new);

 select pg_get_functiondef('private.record_spell_damage_batch(uuid,jsonb)'::regprocedure) into d;
 old:='v_con:=greatest(1,coalesce((v_data#>>''{attributes,CON,value}'')::numeric,(v_data#>>''{attributes,CON}'')::numeric,10));';
 new:='v_con:=greatest(1,private.ir_get_effective_character_attribute(v_target,''CON''));';
 if position(old in d)=0 then raise exception 'batch spell damage CON source fragment missing'; end if;
 execute replace(d,old,new);

 select pg_get_functiondef('private.record_spell_effect(uuid,uuid,text,numeric,integer,text)'::regprocedure) into d;
 old:='v_con:=greatest(1,coalesce((v_data#>>''{attributes,CON,value}'')::numeric,(v_data#>>''{attributes,CON}'')::numeric,10));';
 new:='v_con:=greatest(1,private.ir_get_effective_character_attribute(p_target_character_id,''CON''));';
 if position(old in d)=0 then raise exception 'legacy spell effect CON source fragment missing'; end if;
 execute replace(d,old,new);

 select pg_get_functiondef('private.ir_record_character_death()'::regprocedure) into d;
 old:='v_con:=greatest(1,coalesce((new.character_data#>>''{attributes,CON,value}'')::numeric,(new.character_data#>>''{attributes,CON}'')::numeric,10));';
 new:='v_con:=greatest(1,private.ir_get_effective_character_attribute(new.id,''CON''));';
 if position(old in d)=0 then raise exception 'death trigger CON source fragment missing'; end if;
 execute replace(d,old,new);
end $$;
