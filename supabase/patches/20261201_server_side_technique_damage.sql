-- 2026-12-01: Trusted technique-based damage resolution.
-- Depends on the server-side secure die and damage resolver from
-- 20261201_server_side_combat_damage_roll.sql.
-- Only encounter GM/admin can resolve a learned, published damage technique.

create or replace function private.resolve_combat_technique_damage(
 p_log_id uuid,
 p_technique_id text,
 p_armor_reduction numeric default 0
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
 v_user uuid := auth.uid();
 v_role text;
 v_log public.combat_action_logs%rowtype;
 v_enc public.combat_encounters%rowtype;
 v_actor public.characters%rowtype;
 v_tech public.techniques%rowtype;
 v_learned public.character_techniques%rowtype;
 v_mp numeric;
 v_result jsonb;
 v_note text;
begin
 if v_user is null then raise exception '請先登入。'; end if;
 select role::text into v_role from public.profiles where id=v_user;
 if p_armor_reduction is null or p_armor_reduction < 0 or p_armor_reduction > 100000 then
  raise exception '額外護甲減傷必須介於 0 至 100000。';
 end if;

 select * into v_log from public.combat_action_logs where id=p_log_id for update;
 if not found or v_log.action_type <> 'attack' or v_log.result <> 'hit' then
  raise exception '只有尚未結算傷害的命中攻擊可以使用戰技結算。';
 end if;
 select * into v_enc from public.combat_encounters where id=v_log.encounter_id for update;
 if not found or not (v_enc.gm_id=v_user or v_role in ('admin','super_admin')) then
  raise exception '只有此場戰鬥的 GM 或管理員可以結算戰技。';
 end if;
 if coalesce(v_log.roll_data,'{}'::jsonb) ? 'damage_resolution' then
  raise exception '此攻擊已經結算過傷害，不可重複扣除 HP。';
 end if;

 select * into v_actor from public.characters where id=v_log.actor_character_id for update;
 if not found or private.character_is_dead(v_log.actor_character_id)
    or private.character_is_incapacitated(v_log.actor_character_id) then
  raise exception '攻擊者不存在、正式死亡或目前失能。';
 end if;
 select * into v_tech from public.techniques where id=p_technique_id and status='published';
 if not found then raise exception '找不到可用的正式戰技。'; end if;
 select * into v_learned from public.character_techniques
 where character_id=v_log.actor_character_id and technique_id=p_technique_id
   and status='active' for update;
 if not found then raise exception '角色尚未學會此戰技，或此戰技已遺忘。'; end if;
 if v_tech.damage_dice is null or btrim(v_tech.damage_dice) in ('','—','-') then
  raise exception '此戰技不是直接傷害型戰技，不能使用傷害結算流程。';
 end if;
 if v_tech.damage_dice !~* '^(100|[1-9][0-9]?)D(1000|[1-9][0-9]{0,2})$' then
  raise exception '戰技資料庫中的傷害骰格式不合法，請先修正戰技資料。';
 end if;

 v_mp := coalesce((v_actor.character_data #>> '{derived_stats,current_mp}')::numeric,0);
 if v_tech.mp_cost < 0 or v_mp < v_tech.mp_cost then
  raise exception 'MP 不足：需要 %，目前剩餘 %。',v_tech.mp_cost,v_mp;
 end if;
 perform set_config('ir.allow_character_resource_change','on',true);
 update public.characters
 set character_data=jsonb_set(character_data,'{derived_stats,current_mp}',to_jsonb(v_mp-v_tech.mp_cost),true)
 where id=v_actor.id;

 v_note := '戰技：' || v_tech.name || '（' || v_tech.id || '）；' ||
   coalesce(v_tech.effect_description,'') ||
   '；熟練度 ' || v_learned.proficiency ||
   '；屬性係數 ' || v_tech.primary_attribute || ' × ' || v_tech.attribute_coefficient ||
   '（係數用於攻擊判定；傷害依戰技資料庫骰式及固定傷害加值計算）';

 v_result := private.resolve_combat_damage_roll(
   p_log_id,upper(btrim(v_tech.damage_dice)),v_tech.base_damage_bonus,p_armor_reduction,v_note
 );

 update public.combat_action_logs
 set roll_data=coalesce(roll_data,'{}'::jsonb) || jsonb_build_object(
   'technique_resolution',jsonb_build_object(
     'technique_id',v_tech.id,'technique_name',v_tech.name,
     'mp_cost',v_tech.mp_cost,'mp_before',v_mp,'mp_after',v_mp-v_tech.mp_cost,
     'base_damage_bonus',v_tech.base_damage_bonus,'damage_dice',v_tech.damage_dice,
     'proficiency',v_learned.proficiency,'primary_attribute',v_tech.primary_attribute,
     'attribute_coefficient',v_tech.attribute_coefficient,
     'resolved_by_server',true,'resolved_at',now()
   )
 )
 where id=p_log_id;

 return v_result || jsonb_build_object(
   'technique_id',v_tech.id,'technique_name',v_tech.name,
   'mp_cost',v_tech.mp_cost,'mp_before',v_mp,'mp_after',v_mp-v_tech.mp_cost,
   'damage_dice',v_tech.damage_dice,'base_damage_bonus',v_tech.base_damage_bonus,
   'resolved_by_server',true
 );
end;
$$;

revoke all on function private.resolve_combat_technique_damage(uuid,text,numeric) from public,anon,authenticated;
grant execute on function private.resolve_combat_technique_damage(uuid,text,numeric) to authenticated;

create or replace function public.resolve_combat_technique_damage(
 p_log_id uuid,p_technique_id text,p_armor_reduction numeric default 0
)
returns jsonb
language sql
security invoker
set search_path = ''
as $$
 select private.resolve_combat_technique_damage(p_log_id,p_technique_id,p_armor_reduction);
$$;

revoke all on function public.resolve_combat_technique_damage(uuid,text,numeric) from public,anon;
grant execute on function public.resolve_combat_technique_damage(uuid,text,numeric) to authenticated;

-- Allow the GM of an active encounter to read the learned techniques of
-- that encounter's participants so the combat UI can offer legitimate choices.
drop policy if exists "owners and admins read character techniques" on public.character_techniques;
create policy "owners admins and encounter GMs read character techniques"
on public.character_techniques
for select
to authenticated
using (
  (select private.ir_is_admin())
  or exists (
    select 1 from public.characters c
    where c.id=character_techniques.character_id
      and c.owner_id=(select auth.uid())
  )
  or exists (
    select 1
    from public.combat_participants cp
    join public.combat_encounters ce on ce.id=cp.encounter_id
    where cp.character_id=character_techniques.character_id
      and ce.gm_id=(select auth.uid())
      and ce.status='active'
  )
);
