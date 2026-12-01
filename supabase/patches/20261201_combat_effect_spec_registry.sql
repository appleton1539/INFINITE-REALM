create table if not exists public.combat_effect_specs (
  id uuid primary key default gen_random_uuid(),
  source_kind text not null check (source_kind in ('spell','technique')),
  source_id text not null,
  source_name text not null,
  source_category text not null,
  source_rank text,
  source_description text not null default '',
  effect_key text not null,
  mechanics jsonb not null default '{}'::jsonb,
  implementation_status text not null default 'needs_specification'
    check (implementation_status in ('needs_specification','specified','partially_implemented','implemented','gm_only','deprecated')),
  ai_policy text not null default 'STRICT: Use only mechanics stored in this record. Do not infer missing values, targets, durations, resistance checks, or side effects. If a required field is absent or implementation_status is not implemented, request GM adjudication and do not execute.',
  rule_version integer not null default 1,
  updated_at timestamptz not null default now(),
  unique(source_kind, source_id)
);
create index if not exists combat_effect_specs_lookup_idx on public.combat_effect_specs(source_kind, source_id);
create index if not exists combat_effect_specs_key_status_idx on public.combat_effect_specs(effect_key, implementation_status);
alter table public.combat_effect_specs enable row level security;
revoke all on public.combat_effect_specs from anon, public;
grant select on public.combat_effect_specs to authenticated;
drop policy if exists combat_effect_specs_read_authenticated on public.combat_effect_specs;
create policy combat_effect_specs_read_authenticated on public.combat_effect_specs for select to authenticated using (true);
insert into public.combat_effect_specs
(source_kind,source_id,source_name,source_category,source_rank,source_description,effect_key,implementation_status)
select 'spell',s.id,s.name,s.spell_type,s.rank,coalesce(s.effect_description,''),
case s.spell_type when '直接傷害' then 'damage_direct' when '範圍傷害' then 'damage_area'
when '持續傷害' then 'damage_over_time' when '治療' then 'healing' when '護盾' then 'shield'
when '控制' then 'control' when '增益／減益' then 'buff_debuff' when '召喚' then 'summoning'
when '位移／空間' then 'movement_space' when '功能／輔助' then 'utility'
when '規則干涉' then 'rule_interaction' else 'other' end,'needs_specification'
from public.spells s where s.status='published'
on conflict(source_kind,source_id) do update set source_name=excluded.source_name,source_category=excluded.source_category,
source_rank=excluded.source_rank,source_description=excluded.source_description,effect_key=excluded.effect_key,updated_at=now();
insert into public.combat_effect_specs
(source_kind,source_id,source_name,source_category,source_rank,source_description,effect_key,implementation_status)
select 'technique',t.id,t.name,t.technique_type,t.rank,coalesce(t.effect_description,''),
case t.technique_type
when '單體攻擊' then 'damage_direct' when '遠程攻擊' then 'damage_direct' when '穿刺' then 'damage_direct'
when '近身攻擊' then 'damage_direct' when '反擊' then 'counter' when '防禦' then 'defense'
when '防禦／格擋' then 'defense' when '破甲' then 'armor_break' when '破防' then 'defense_break'
when '弱化' then 'debuff' when '失衡' then 'off_balance' when '控制' then 'control'
when '擒拿' then 'grapple' when '摔投' then 'throw' when '連擊' then 'multi_hit'
when '連射' then 'multi_shot' when '範圍攻擊' then 'damage_area' when '近身範圍' then 'damage_area'
when '範圍／失衡' then 'damage_area_off_balance' when '迎擊' then 'intercept'
when '區域控制' then 'zone_control' when '架勢' then 'stance' when '蓄力' then 'charge'
when '拔刀' then 'draw_attack' when '突進' then 'charge_movement'
when '魔力強化' then 'empowered_attack' when '魔力強化／範圍' then 'empowered_area_attack'
when '重擊／破勢' then 'heavy_guard_break' else 'other' end,'needs_specification'
from public.techniques t where t.status='published'
on conflict(source_kind,source_id) do update set source_name=excluded.source_name,source_category=excluded.source_category,
source_rank=excluded.source_rank,source_description=excluded.source_description,effect_key=excluded.effect_key,updated_at=now();
