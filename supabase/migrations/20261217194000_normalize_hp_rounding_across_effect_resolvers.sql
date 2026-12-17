-- Normalize HP values before and after status/damage resolution.
-- This keeps character HP, damage events, action logs and RPC summaries aligned.
do $$
declare
  r record;
  v_ddl text;
  v_new text;
begin
  for r in
    select p.oid,p.proname,pg_get_functiondef(p.oid) as ddl
    from pg_proc p
    join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='private'
      and p.proname in (
        'ir_apply_instant_damage_trusted',
        'ir_tick_encounter_effects_trusted',
        'tick_character_effect',
        'record_spell_damage_batch',
        'record_spell_effect',
        'resolve_combat_spell_damage'
      )
    order by p.proname,p.oid
  loop
    v_ddl:=r.ddl;
    v_new:=v_ddl;
    if r.proname='ir_apply_instant_damage_trusted' then
      v_new:=regexp_replace(v_new,'v_hp_before:=coalesce\(([^;]+)\);','v_hp_before:=round(coalesce(\1));','g');
      v_new:=regexp_replace(v_new,'v_hp_after:=greatest\(-v_con,v_hp_before-v_remaining\);','v_hp_after:=greatest(-v_con,round(v_hp_before-v_remaining));','g');
    elsif r.proname='ir_tick_encounter_effects_trusted' then
      v_new:=regexp_replace(v_new,'v_current := coalesce\(([^;]+)\);','v_current := round(coalesce(\1));','g');
      v_new:=regexp_replace(v_new,'v_next := greatest\(-v_con,v_current-v_remaining\);','v_next := greatest(-v_con,round(v_current-v_remaining));','g');
      v_new:=regexp_replace(v_new,'v_next := least\(v_max,v_current\+v_effect\.amount\*v_effect\.stack_count\);','v_next := least(round(v_max),round(v_current+v_effect.amount*v_effect.stack_count));','g');
    elsif r.proname='tick_character_effect' then
      v_new:=replace(v_new,'v_current:=coalesce((v_data#>>''{derived_stats,current_hp}'')::numeric,(v_data#>>''{derived_stats,HP,value}'')::numeric,0);','v_current:=round(coalesce((v_data#>>''{derived_stats,current_hp}'')::numeric,(v_data#>>''{derived_stats,HP,value}'')::numeric,0));');
      v_new:=regexp_replace(v_new,'v_next:=greatest\(-v_con,v_current-v_remaining\);','v_next:=greatest(-v_con,round(v_current-v_remaining));','g');
      v_new:=regexp_replace(v_new,'v_next:=least\(v_max,v_current\+v_effect\.amount\);','v_next:=least(round(v_max),round(v_current+v_effect.amount));','g');
    elsif r.proname='record_spell_damage_batch' then
      v_new:=replace(v_new,'v_current:=coalesce((v_data#>>''{derived_stats,current_hp}'')::numeric,(v_data#>>''{derived_stats,HP,value}'')::numeric,0);','v_current:=round(coalesce((v_data#>>''{derived_stats,current_hp}'')::numeric,(v_data#>>''{derived_stats,HP,value}'')::numeric,0));');
      v_new:=regexp_replace(v_new,'v_next:=greatest\(-v_con,v_current-v_remaining\);','v_next:=greatest(-v_con,round(v_current-v_remaining));','g');
    elsif r.proname='record_spell_effect' then
      v_new:=replace(v_new,'v_current:=coalesce((v_data#>>''{derived_stats,current_hp}'')::numeric,(v_data#>>''{derived_stats,HP,value}'')::numeric,0);','v_current:=round(coalesce((v_data#>>''{derived_stats,current_hp}'')::numeric,(v_data#>>''{derived_stats,HP,value}'')::numeric,0));');
    elsif r.proname='resolve_combat_spell_damage' then
      v_new:=regexp_replace(v_new,'v_hp_before := coalesce\(([^;]+)\);','v_hp_before := round(coalesce(\1));','g');
    end if;
    if v_new=v_ddl then raise exception 'No integer HP rounding replacement applied to %',r.proname; end if;
    execute v_new;
  end loop;
end $$;
