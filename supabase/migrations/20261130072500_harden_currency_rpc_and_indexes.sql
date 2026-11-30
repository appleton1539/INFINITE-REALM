grant usage on schema private to authenticated;

create or replace function public.set_instance_contribution(
  p_instance_id uuid,
  p_user_id uuid,
  p_score integer,
  p_note text default ''
)
returns jsonb
language sql
security invoker
set search_path = ''
as $api$
  select private.ir_set_instance_contribution(p_instance_id,p_user_id,p_score,p_note);
$api$;

create or replace function public.settle_instance(
  p_instance_id uuid,
  p_difficulty smallint,
  p_completion_percent smallint
)
returns jsonb
language sql
security invoker
set search_path = ''
as $api$
  select private.ir_settle_instance(p_instance_id,p_difficulty,p_completion_percent);
$api$;

create index if not exists instance_contributions_user_idx
  on public.instance_contributions(user_id);
create index if not exists instance_contributions_updated_by_idx
  on public.instance_contributions(updated_by);
create index if not exists instance_settlements_settled_by_idx
  on public.instance_settlements(settled_by);
create index if not exists instance_settlements_world_heart_winner_idx
  on public.instance_settlements(world_heart_winner);
