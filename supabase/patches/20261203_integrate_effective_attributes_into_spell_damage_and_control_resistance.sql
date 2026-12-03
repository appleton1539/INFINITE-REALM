-- 2026-12-03: connect temporary attributes to spell damage and control resistance.
-- Existing authorization, immutable spell snapshots, damage typing, HP updates,
-- status timing and server-authoritative dice remain unchanged.

do $$
declare d text; new text;
begin
 -- Control resistance uses the target's effective attribute from metadata.
 select pg_get_functiondef('private.resist_character_control(uuid,integer,integer)'::regprocedure) into d;
 d:=regexp_replace(d,
   'v_attrs := v_data->''attributes'';[[:space:]]*if jsonb_typeof\(v_attrs->\(v_effect\.metadata->>''resistance_attribute''\)\)=''object'' then[[:space:]]*v_attr := \(v_attrs->\(v_effect\.metadata->>''resistance_attribute''\)->>''value''\)::numeric;[[:space:]]*else[[:space:]]*v_attr := \(v_attrs->>\(v_effect\.metadata->>''resistance_attribute''\)\)::numeric;[[:space:]]*end if;',
   'v_attr:=private.ir_get_effective_character_attribute(v_character_id,v_effect.metadata->>''resistance_attribute'');','');
 if position('ir_get_effective_character_attribute(v_character_id' in d)=0 then raise exception 'control resistance replace failed'; end if;
 execute d;

 -- Generic instant damage formula reads the caster's effective attributes;
 -- target CON determines the death threshold.
 select pg_get_functiondef('private.ir_apply_instant_damage_trusted(uuid,uuid,uuid,text)'::regprocedure) into d;
 new:='v_attributes:=jsonb_build_object(''str'',to_jsonb(private.ir_get_effective_character_attribute((select character_id from public.spell_cast_logs where id=p_cast_log_id),''STR'')),'||
 '''dex'',to_jsonb(private.ir_get_effective_character_attribute((select character_id from public.spell_cast_logs where id=p_cast_log_id),''DEX'')),'||
 '''con'',to_jsonb(private.ir_get_effective_character_attribute((select character_id from public.spell_cast_logs where id=p_cast_log_id),''CON'')),'||
 '''int'',to_jsonb(private.ir_get_effective_character_attribute((select character_id from public.spell_cast_logs where id=p_cast_log_id),''INT'')),'||
 '''wis'',to_jsonb(private.ir_get_effective_character_attribute((select character_id from public.spell_cast_logs where id=p_cast_log_id),''WIS'')),'||
 '''cha'',to_jsonb(private.ir_get_effective_character_attribute((select character_id from public.spell_cast_logs where id=p_cast_log_id),''CHA'')),'||
 '''wil'',to_jsonb(private.ir_get_effective_character_attribute((select character_id from public.spell_cast_logs where id=p_cast_log_id),''WIL'')),'||
 '''luk'',to_jsonb(private.ir_get_effective_character_attribute((select character_id from public.spell_cast_logs where id=p_cast_log_id),''LUK'')));';
 d:=regexp_replace(d,'v_attributes:=jsonb_build_object\(.*?\);',new,'');
 if position('ir_get_effective_character_attribute((select character_id' in d)=0 then raise exception 'instant damage caster replace failed'; end if;
 if position('v_con:=greatest(1,coalesce((v_data#>>''{attributes,CON,value}'')::numeric,(v_data#>>''{attributes,CON}'')::numeric,10));' in d)=0 then raise exception 'instant damage target CON source fragment missing'; end if;
 d:=replace(d,'v_con:=greatest(1,coalesce((v_data#>>''{attributes,CON,value}'')::numeric,(v_data#>>''{attributes,CON}'')::numeric,10));',
 'v_con:=greatest(1,private.ir_get_effective_character_attribute(p_target_character_id,''CON''));');
 execute d;

 -- Legacy direct spell damage uses effective caster INT.
 select pg_get_functiondef('private.resolve_combat_spell_damage(uuid,uuid,numeric,text)'::regprocedure) into d;
 if position('v_int:=coalesce((v_caster.character_data #>> ''{attributes,INT}'')::numeric,0);' in d)=0 then raise exception 'legacy spell INT source fragment missing'; end if;
 d:=replace(d,'v_int:=coalesce((v_caster.character_data #>> ''{attributes,INT}'')::numeric,0);',
 'v_int:=private.ir_get_effective_character_attribute(v_cast.character_id,''INT'');');
 execute d;
end $$;
