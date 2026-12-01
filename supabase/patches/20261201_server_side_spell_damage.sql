-- 2026-12-01: Server-side one-shot damage spell resolution.
-- Depends on 20261201_server_side_combat_damage_roll.sql (private.ir_secure_die).

alter table public.spell_cast_logs
  add column if not exists combat_action_log_id uuid
  references public.combat_action_logs(id) on delete set null;

create unique index if not exists spell_cast_logs_combat_action_log_uidx
  on public.spell_cast_logs(combat_action_log_id)
  where combat_action_log_id is not null;

-- Link future spell casts to their combat action log.
do $$
declare v_def text;
begin
 v_def := pg_get_functiondef('private.cast_character_spell(uuid,text,integer)'::regprocedure);
 if position('update public.spell_cast_logs set combat_action_log_id=v_action_log where id=v_log_id;' in v_def)=0 then
  v_def := replace(v_def,'returning id into v_action_log;',
   'returning id into v_action_log; update public.spell_cast_logs set combat_action_log_id=v_action_log where id=v_log_id;');
 end if;
 execute v_def;

 -- Permit the shared damage engine to settle both weapon attacks and spellcasting logs.
 v_def := pg_get_functiondef('private.resolve_combat_damage(uuid,numeric,numeric,text)'::regprocedure);
 v_def := replace(v_def,'v_log.action_type <> ''attack''','v_log.action_type not in (''attack'',''spellcasting'')');
 execute v_def;

 v_def := pg_get_functiondef('private.resolve_combat_damage_roll(uuid,text,integer,numeric,text)'::regprocedure);
 v_def := replace(v_def,'v_log.action_type <> ''attack''','v_log.action_type not in (''attack'',''spellcasting'')');
 execute v_def;
end;
$$;

create or replace function private.resolve_combat_spell_damage(
 p_action_log_id uuid,
 p_target_character_id uuid,
 p_armor_reduction numeric default 0,
 p_damage_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
 v_user uuid:=auth.uid();
 v_role text;
 v_log public.combat_action_logs%rowtype;
 v_enc public.combat_encounters%rowtype;
 v_cast public.spell_cast_logs%rowtype;
 v_spell public.spells%rowtype;
 v_caster public.characters%rowtype;
 v_match text[];
 v_count integer;
 v_sides integer;
 v_rolls integer[]:=array[]::integer[];
 v_roll integer;
 v_total integer:=0;
 v_int numeric;
 v_flat numeric;
 v_raw numeric;
 v_note text;
 v_result jsonb;
 i integer;
begin
 if v_user is null then raise exception '請先登入。'; end if;
 select role::text into v_role from public.profiles where id=v_user;
 if p_armor_reduction is null or p_armor_reduction<0 or p_armor_reduction>100000 then
  raise exception '額外護甲減傷必須介於 0 至 100000。';
 end if;

 select * into v_log from public.combat_action_logs where id=p_action_log_id for update;
 if not found or v_log.action_type<>'spellcasting' or v_log.result<>'submitted' then
  raise exception '找不到待結算的施法紀錄，或該法術已經處理。';
 end if;
 select * into v_enc from public.combat_encounters where id=v_log.encounter_id for update;
 if not found or v_enc.status<>'active' or not(v_enc.gm_id=v_user or v_role in ('admin','super_admin')) then
  raise exception '只有此場進行中戰鬥的 GM 或管理員可以結算法術。';
 end if;
 if not exists(select 1 from public.combat_participants where encounter_id=v_enc.id and character_id=p_target_character_id and is_active) then
  raise exception '目標不是此場戰鬥的有效參戰者。';
 end if;
 if private.character_is_dead(p_target_character_id) then
  raise exception '目標已正式死亡，不能再受到法術傷害。';
 end if;

 select * into v_cast from public.spell_cast_logs where combat_action_log_id=p_action_log_id for update;
 if not found or v_cast.resolution_status<>'pending' then
  raise exception '找不到待處理的法術施放紀錄，或該法術已結算。';
 end if;
 if v_cast.encounter_id<>v_enc.id or v_cast.character_id<>v_log.actor_character_id then
  raise exception '法術施放紀錄與戰鬥行動紀錄不一致。';
 end if;

 select * into v_spell from public.spells where id=v_cast.spell_id and status='published';
 if not found or v_spell.spell_type not in ('直接傷害','範圍傷害') then
  raise exception '目前只支援直接傷害與一次性範圍傷害法術自動結算。';
 end if;
 if v_spell.mp_cost_review_required or v_spell.mp_cost is null then
  raise exception '法術 MP 消耗資料待核對，不能自動結算。';
 end if;
 v_match:=regexp_match(upper(btrim(coalesce(v_spell.damage_dice,''))),'^(100|[1-9][0-9]?)D(1000|[1-9][0-9]{0,2})$');
 if v_match is null then raise exception '此法術的傷害骰未設定為標準骰式，需由 GM 個別裁定。'; end if;
 v_count:=v_match[1]::integer;
 v_sides:=v_match[2]::integer;
 if v_count<1 or v_count>100 or v_sides<2 or v_sides>1000 then
  raise exception '法術傷害骰超出支援範圍。';
 end if;

 select * into v_caster from public.characters where id=v_cast.character_id for update;
 if not found then raise exception '找不到施法者角色。'; end if;
 v_int:=coalesce((v_caster.character_data #>> '{attributes,INT}')::numeric,0);
 v_flat:=coalesce(v_spell.base_damage_bonus,0)+v_int*coalesce(v_spell.int_coefficient,0);

 for i in 1..v_count loop
  v_roll:=private.ir_secure_die(v_sides);
  v_rolls:=array_append(v_rolls,v_roll);
  v_total:=v_total+v_roll;
 end loop;
 v_raw:=greatest(0,v_total+v_flat);
 v_note:='法術：'||v_spell.name||'（'||v_spell.id||'）；INT '||v_int||
   ' × '||coalesce(v_spell.int_coefficient,0)||'；固定值 '||
   coalesce(v_spell.base_damage_bonus,0)||'；骰式 '||upper(v_spell.damage_dice)||
   ' ['||array_to_string(v_rolls,', ')||']；'||coalesce(left(btrim(coalesce(p_damage_note,'')),180),'法術傷害');

 update public.combat_action_logs
 set target_character_id=p_target_character_id,result='hit',
     detail=concat_ws('；',nullif(detail,''),'法術目標：'||p_target_character_id::text),
     roll_data=coalesce(roll_data,'{}'::jsonb)||jsonb_build_object(
       'server_spell_damage',jsonb_build_object(
         'spell_id',v_spell.id,'spell_name',v_spell.name,'damage_dice',upper(v_spell.damage_dice),
         'dice',to_jsonb(v_rolls),'dice_total',v_total,'base_damage_bonus',v_spell.base_damage_bonus,
         'int',v_int,'int_coefficient',v_spell.int_coefficient,'flat_damage',v_flat,
         'raw_damage',v_raw,'rolled_by_server',true,'rolled_at',now()
       )
     )
 where id=p_action_log_id;

 v_result:=private.resolve_combat_damage(p_action_log_id,v_raw,p_armor_reduction,v_note);

 update public.spell_cast_logs
 set resolution_status='success',resolved_by=v_user,resolved_at=now(),
     resolution_note='傷害已由伺服器結算；目標角色：'||p_target_character_id::text
 where id=v_cast.id;

 return v_result||jsonb_build_object(
   'spell_id',v_spell.id,'spell_name',v_spell.name,'damage_dice',upper(v_spell.damage_dice),
   'dice',to_jsonb(v_rolls),'dice_total',v_total,'int',v_int,
   'int_coefficient',v_spell.int_coefficient,'flat_damage',v_flat,
   'rolled_by_server',true
 );
end;
$$;

revoke all on function private.resolve_combat_spell_damage(uuid,uuid,numeric,text) from public,anon,authenticated;
grant execute on function private.resolve_combat_spell_damage(uuid,uuid,numeric,text) to authenticated;

create or replace function public.resolve_combat_spell_damage(
 p_action_log_id uuid,p_target_character_id uuid,
 p_armor_reduction numeric default 0,p_damage_note text default null
)
returns jsonb
language sql
security invoker
set search_path = ''
as $$
 select private.resolve_combat_spell_damage(p_action_log_id,p_target_character_id,p_armor_reduction,p_damage_note);
$$;

revoke all on function public.resolve_combat_spell_damage(uuid,uuid,numeric,text) from public,anon;
grant execute on function public.resolve_combat_spell_damage(uuid,uuid,numeric,text) to authenticated;
