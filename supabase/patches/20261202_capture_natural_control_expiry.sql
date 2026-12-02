-- Capture natural control-effect expiry as an idempotent derivation queue item.
-- This deliberately queues, but does not apply, a derived effect.
create table if not exists private.character_effect_derivation_queue (
  id uuid primary key default gen_random_uuid(),
  source_effect_id uuid not null unique,
  character_id uuid not null references public.characters(id) on delete cascade,
  source_effect_spec_id uuid not null references public.combat_effect_specs(id) on delete restrict,
  source_effect_key text not null,
  target_effect_key text,
  target_parameters jsonb not null default '{}'::jsonb,
  status text not null default 'blocked',
  blockers jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint character_effect_derivation_status_chk check (status in ('pending','blocked','applied','cancelled')),
  constraint character_effect_derivation_params_object_chk check (jsonb_typeof(target_parameters)='object'),
  constraint character_effect_derivation_blockers_array_chk check (jsonb_typeof(blockers)='array')
);
create index if not exists character_effect_derivation_queue_status_created_idx
  on private.character_effect_derivation_queue(status,created_at);
alter table private.character_effect_derivation_queue enable row level security;
revoke all on table private.character_effect_derivation_queue from public,anon,authenticated;

create or replace function private.ir_capture_natural_control_expiry()
returns trigger language plpgsql security definer set search_path = ''
as $function$
declare
 v_validation jsonb;
 v_component jsonb;
 v_runtime jsonb;
 v_target_key text;
 v_target_params jsonb;
 v_status text;
 v_blockers jsonb;
begin
 if old.status<>'active' or new.status<>'expired' or old.effect_type<>'control'
    or old.source_effect_spec_id is null or old.effect_key is null then return new; end if;
 -- Successful resistance is cancellation, not natural expiry.
 if coalesce((new.metadata#>>'{last_resistance_check,success}')::boolean,true) is not false then return new; end if;
 v_validation:=private.ir_validate_post_expiry_contract(old.source_effect_spec_id,old.effect_key);
 v_blockers:=coalesce(v_validation->'blockers','[]'::jsonb);
 v_target_key:=v_validation->>'post_expiry_effect_key';
 v_status:=case when coalesce((v_validation->>'ready_for_execution')::boolean,false) then 'pending' else 'blocked' end;
 select e.value into v_component
 from public.combat_effect_specs s
 cross join lateral jsonb_array_elements(coalesce(s.mechanics->'effect_components','[]'::jsonb)) e(value)
 where s.id=old.source_effect_spec_id and e.value->>'effect_key'=old.effect_key limit 1;
 v_runtime:=v_component->'runtime';
 v_target_params:=case when jsonb_typeof(v_runtime->'post_expiry_parameters')='object'
                       then v_runtime->'post_expiry_parameters' else '{}'::jsonb end;
 insert into private.character_effect_derivation_queue(
  source_effect_id,character_id,source_effect_spec_id,source_effect_key,
  target_effect_key,target_parameters,status,blockers,updated_at
 ) values(old.id,old.character_id,old.source_effect_spec_id,old.effect_key,
          v_target_key,v_target_params,v_status,v_blockers,now())
 on conflict(source_effect_id) do nothing;
 return new;
end;
$function$;
revoke all on function private.ir_capture_natural_control_expiry() from public,anon,authenticated;
drop trigger if exists trg_capture_natural_control_expiry on public.character_effects;
create trigger trg_capture_natural_control_expiry
after update of status on public.character_effects
for each row when(old.status='active' and new.status='expired')
execute function private.ir_capture_natural_control_expiry();
