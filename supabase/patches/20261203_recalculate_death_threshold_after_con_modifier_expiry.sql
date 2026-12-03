-- INFINITE REALM: Re-evaluate HP incapacitation/death threshold when a CON modifier expires.
-- Idempotent definition patch: preserve the deployed function and add a post-expiry reconciliation.
do $$
declare
  v_def text;
  v_old text;
  v_new text;
begin
  select pg_get_functiondef('private.tick_character_effect(uuid,integer)'::regprocedure)
    into v_def;

  v_old := 'declare v_user uuid:=auth.uid(); v_role text; v_effect public.character_effects%rowtype; v_cast public.spell_cast_logs%rowtype; v_enc public.combat_encounters%rowtype; v_data jsonb; v_current numeric; v_max numeric; v_next numeric; v_con numeric; v_remaining numeric; v_absorbed numeric:=0; v_damage_event jsonb; v_shield_amount numeric; v_shield public.character_effects%rowtype;';
  v_new := 'declare v_user uuid:=auth.uid(); v_role text; v_effect public.character_effects%rowtype; v_cast public.spell_cast_logs%rowtype; v_enc public.combat_encounters%rowtype; v_data jsonb; v_current numeric; v_max numeric; v_next numeric; v_con numeric; v_remaining numeric; v_absorbed numeric:=0; v_damage_event jsonb; v_shield_amount numeric; v_shield public.character_effects%rowtype; v_expired_con numeric; v_after_dead boolean; v_after_hp numeric;';
  if position(v_old in v_def)=0 then raise exception 'tick_character_effect declaration anchor not found'; end if;
  v_def:=replace(v_def,v_old,v_new);

  v_old := 'update public.character_effects set last_tick_round=p_round_number,remaining_rounds=greatest(0,remaining_rounds-1),status=case when remaining_rounds<=1 then ''expired'' else ''active'' end,updated_at=now(),last_tick_at=now() where id=p_effect_id;';
  v_new := v_old || '
if v_effect.effect_type in (''buff'',''debuff'')
   and v_effect.metadata ? ''attribute_modifiers''
   and v_effect.metadata->''attribute_modifiers'' ? ''CON''
   and v_effect.remaining_rounds<=1 then
  select character_data into v_data from public.characters where id=v_effect.character_id for update;
  if found then
    v_expired_con:=greatest(1,private.ir_get_effective_character_attribute(v_effect.character_id,''CON''));
    v_after_hp:=coalesce((v_data#>>''{derived_stats,current_hp}'')::numeric,(v_data#>>''{derived_stats,HP,value}'')::numeric,0);
    v_after_dead:=coalesce((v_data#>>''{derived_stats,dead}'')::boolean,false) or v_after_hp<=-v_expired_con;
    perform set_config(''ir.allow_character_resource_change'',''on'',true);
    update public.characters
    set character_data=jsonb_set(
      jsonb_set(
        jsonb_set(character_data,''{derived_stats,incapacitated}'',to_jsonb((not v_after_dead) and v_after_hp<=0),true),
        ''{derived_stats,dead}'',to_jsonb(v_after_dead),true
      ),
      ''{derived_stats,death_threshold}'',to_jsonb(-v_expired_con),true
    )
    where id=v_effect.character_id;
  end if;
end if;';
  if position(v_old in v_def)=0 then raise exception 'tick_character_effect expiry anchor not found'; end if;
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;
end $$;
