-- Allow guests to read the standard combat effect catalog.
-- RLS remains enabled; only SELECT on the definition registry is exposed.
grant select on table public.combat_effect_definitions to anon;
drop policy if exists combat_effect_definitions_read_anon on public.combat_effect_definitions;
create policy combat_effect_definitions_read_anon
on public.combat_effect_definitions
for select
to anon
using (true);
