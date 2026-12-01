-- INFINITE REALM: combat rule-engine hardening
-- Applied to the live Supabase project on 2026-12-01.
-- This patch expects the existing combat RPCs to have been created already.
-- It is intentionally kept under supabase/patches rather than the initial
-- migration chain because the live combat schema currently predates its
-- complete migration history in this repository.

create or replace function private.ir_secure_d20()
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  b bytea;
  n bigint;
  v_limit bigint := 4294967280; -- floor(2^32 / 20) * 20
begin
  loop
    b := extensions.gen_random_bytes(4);
    n := get_byte(b,0)::bigint * 16777216
       + get_byte(b,1)::bigint * 65536
       + get_byte(b,2)::bigint * 256
       + get_byte(b,3)::bigint;
    exit when n < v_limit;
  end loop;
  return (n % 20)::integer + 1;
end;
$$;

revoke all on function private.ir_secure_d20() from public, anon, authenticated;

do $$
declare
  v_def text;
  v_old text;
  v_new text;
begin
  -- Attack RPC: validate nullable AP costs and use the secure D20 helper.
  v_def := pg_get_functiondef('private.resolve_combat_attack(uuid,uuid,uuid,text,integer,integer,text,text,text,integer,integer,integer,integer,integer)'::regprocedure);

  if position('private.ir_secure_d20()' in v_def) = 0 then
    v_def := replace(v_def, 'floor(random()*20)::integer+1', 'private.ir_secure_d20()');
  end if;

  if position('p_action_point_cost is null' in v_def) = 0 then
    v_old := 'if p_action_point_cost<0 or v_actor.current_action_points<p_action_point_cost then raise exception ''攻擊者行動點數不足。'';end if;';
    v_new := 'if p_action_point_cost is null or p_action_point_cost<0 or p_action_point_cost>20 then raise exception ''攻擊 AP 消耗必須介於 0 至 20。'';end if; if v_actor.current_action_points<p_action_point_cost then raise exception ''攻擊者行動點數不足。'';end if;';
    if position(v_old in v_def) = 0 then raise exception 'Cannot locate attack AP validation clause'; end if;
    v_def := replace(v_def, v_old, v_new);
  end if;

  if position('p_reaction_action_point_cost is null' in v_def) = 0 then
    v_old := 'if p_reaction_action_point_cost<0 or v_target.current_action_points<p_reaction_action_point_cost then raise exception ''防禦者行動點數不足，無法執行反應。'';end if;';
    v_new := 'if p_reaction_action_point_cost is null or p_reaction_action_point_cost<0 or p_reaction_action_point_cost>20 then raise exception ''防禦反應 AP 消耗必須介於 0 至 20。'';end if; if v_target.current_action_points<p_reaction_action_point_cost then raise exception ''防禦者行動點數不足，無法執行反應。'';end if;';
    if position(v_old in v_def) = 0 then raise exception 'Cannot locate reaction AP validation clause'; end if;
    v_def := replace(v_def, v_old, v_new);
  end if;
  v_def := replace(v_def, 'p_action_point_cost<0 or p_action_point_cost>20', 'p_action_point_cost<1 or p_action_point_cost>20');
  v_def := replace(v_def, 'p_reaction_action_point_cost<0 or p_reaction_action_point_cost>20', 'p_reaction_action_point_cost<1 or p_reaction_action_point_cost>20');
  execute v_def;

  -- Counterattack: secure D20 and allow the current encounter GM.
  v_def := pg_get_functiondef('private.resolve_combat_counter_attack(uuid,text,integer,integer,integer,integer)'::regprocedure);
  if position('private.ir_secure_d20()' in v_def) = 0 then
    v_def := replace(v_def, 'floor(random()*20)::integer+1', 'private.ir_secure_d20()');
  end if;
  v_old := 'if v_role not in (''gm'',''admin'',''super_admin'') then raise exception ''只有 GM 或管理員可以執行反擊判定。''; end if;';
  v_def := replace(v_def, v_old, '');
  v_def := replace(v_def, 'p_action_point_cost<0 or v_counterer.current_action_points<p_action_point_cost', 'p_action_point_cost is null or p_action_point_cost<1 or p_action_point_cost>20 or v_counterer.current_action_points<p_action_point_cost');
  v_def := replace(v_def, 'array[''all'',''attack'']', 'array[''all'',''attack'',''reactions'']');
  execute v_def;

  -- Damage settlement: authorize by encounter GM, not by global GM role only.
  v_def := pg_get_functiondef('private.resolve_combat_damage(uuid,numeric,numeric,text)'::regprocedure);
  if position('v_enc public.combat_encounters%rowtype' in v_def) = 0 then
    v_def := replace(v_def,
      '  v_log public.combat_action_logs%rowtype;',
      '  v_log public.combat_action_logs%rowtype;' || E'\n  v_enc public.combat_encounters%rowtype;');
  end if;

  if position('此場戰鬥的 GM 或管理員' in v_def) = 0 then
    v_old := substring(v_def from position('  if v_role not in' in v_def) for position('  if p_raw_damage' in v_def)-position('  if v_role not in' in v_def));
    if v_old = '' or position('只有 GM 或管理員可以結算武器傷害' in v_old) = 0 then
      raise exception 'Cannot locate legacy damage role clause';
    end if;
    v_def := replace(v_def, v_old, '');
    v_old := E'  if not found or v_log.action_type <> ''attack'' or v_log.result <> ''hit'' then\n    raise exception ''只有尚未結算傷害的命中攻擊可以結算。'';\n  end if;';
    v_new := v_old || E'\n\n  select * into v_enc from public.combat_encounters where id=v_log.encounter_id for update;\n  if not found or not (v_enc.gm_id=v_user or v_role in (''admin'',''super_admin'')) then\n    raise exception ''只有此場戰鬥的 GM 或管理員可以結算傷害。'';\n  end if;';
    if position(v_old in v_def) = 0 then raise exception 'Cannot locate damage authorization insertion point'; end if;
    v_def := replace(v_def, v_old, v_new);
  end if;
  execute v_def;
end $$;
