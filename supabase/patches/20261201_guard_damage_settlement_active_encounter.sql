create or replace function private.ir_guard_damage_settlement_active_encounter()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_status text;
begin
  if new.result = 'hit_damage_applied'
     and old.result is distinct from 'hit_damage_applied' then
    if old.result <> 'hit' then
      raise exception '只有命中且尚未結算的攻擊可以進入傷害完成狀態。';
    end if;
    select status into v_status
    from public.combat_encounters
    where id = new.encounter_id
    for update;
    if v_status is distinct from 'active' then
      raise exception '戰鬥已結束或不存在，不能再結算傷害。';
    end if;
    if coalesce(old.roll_data, '{}'::jsonb) ? 'damage_resolution' then
      raise exception '此攻擊已經結算過傷害，不可重複結算。';
    end if;
  end if;
  return new;
end;
$$;
drop trigger if exists ir_guard_damage_settlement_active_encounter on public.combat_action_logs;
create trigger ir_guard_damage_settlement_active_encounter
before update of result on public.combat_action_logs
for each row execute function private.ir_guard_damage_settlement_active_encounter();
revoke all on function private.ir_guard_damage_settlement_active_encounter() from public, anon, authenticated;
