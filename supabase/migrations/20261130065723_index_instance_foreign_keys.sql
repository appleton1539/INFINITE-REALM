create index if not exists instances_scenario_entry_idx
  on public.instances(scenario_entry_id) where scenario_entry_id is not null;
create index if not exists instances_created_by_idx
  on public.instances(created_by);
create index if not exists instance_members_character_idx
  on public.instance_members(character_id);
create index if not exists instance_members_reviewed_by_idx
  on public.instance_members(reviewed_by) where reviewed_by is not null;
