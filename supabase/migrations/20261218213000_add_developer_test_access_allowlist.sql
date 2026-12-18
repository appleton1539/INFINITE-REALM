create table if not exists public.developer_test_instance_access (
  instance_id uuid not null references public.instances(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  is_active boolean not null default true,
  granted_by uuid references auth.users(id) on delete set null,
  granted_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (instance_id, user_id)
);

alter table public.developer_test_instance_access enable row level security;
revoke all on public.developer_test_instance_access from anon, authenticated;
grant all on public.developer_test_instance_access to service_role;

create or replace function private.ir_set_developer_test_instance_access(
  p_instance_id uuid,
  p_user_id uuid,
  p_enabled boolean
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_actor_role text;
  v_target_role text;
  v_instance public.instances%rowtype;
begin
  if v_actor is null then
    raise exception 'Authentication required';
  end if;
  if p_enabled is null then
    raise exception 'Access state is required';
  end if;

  select p.role::text into v_actor_role
  from public.profiles p where p.id = v_actor;

  select i.* into v_instance
  from public.instances i
  where i.id = p_instance_id
  for update;

  if not found
     or v_instance.test_mode is not true
     or v_instance.visibility <> 'private'
     or v_instance.max_players <> 1
     or v_instance.status <> 'recruiting' then
    raise exception 'Developer test instance is unavailable for access management';
  end if;

  if v_instance.gm_id <> v_actor
     and coalesce(v_actor_role,'') not in ('admin','super_admin') then
    raise exception 'Only the instance GM or an administrator can manage test access';
  end if;

  select p.role::text into v_target_role
  from public.profiles p where p.id = p_user_id;

  if v_target_role is distinct from 'player' then
    raise exception 'Only a normal player account can be granted developer test access';
  end if;

  if p_enabled and exists (
    select 1 from public.characters c where c.owner_id = p_user_id
  ) then
    raise exception 'The selected player account already owns a character; use a fresh player account';
  end if;

  insert into public.developer_test_instance_access(
    instance_id,user_id,is_active,granted_by,granted_at,updated_at
  )
  values(p_instance_id,p_user_id,p_enabled,v_actor,now(),now())
  on conflict(instance_id,user_id) do update
    set is_active=excluded.is_active,
        granted_by=excluded.granted_by,
        updated_at=now();

  return jsonb_build_object(
    'instance_id',p_instance_id,
    'user_id',p_user_id,
    'is_active',p_enabled
  );
end;
$function$;

revoke all on function private.ir_set_developer_test_instance_access(uuid,uuid,boolean) from public,anon;
grant execute on function private.ir_set_developer_test_instance_access(uuid,uuid,boolean) to authenticated;

create or replace function public.set_developer_test_instance_access(
  p_instance_id uuid,
  p_user_id uuid,
  p_enabled boolean
)
returns jsonb
language sql
security invoker
set search_path = ''
as $function$
  select private.ir_set_developer_test_instance_access(p_instance_id,p_user_id,p_enabled);
$function$;

revoke all on function public.set_developer_test_instance_access(uuid,uuid,boolean) from public,anon;
grant execute on function public.set_developer_test_instance_access(uuid,uuid,boolean) to authenticated;

do $migration$
declare
  v_def text;
  v_anchor text;
  v_insert text;
begin
  v_def := pg_get_functiondef('private.ir_create_developer_test_character(uuid,text)'::regprocedure);
  v_anchor := '  if v_instance.gm_id = v_user_id then';
  v_insert := E'  if not exists (\n    select 1 from public.developer_test_instance_access a\n    where a.instance_id = p_instance_id and a.user_id = v_user_id and a.is_active = true\n  ) then\n    raise exception ''This account is not authorized for this developer test'';\n  end if;\n\n';
  if position(v_anchor in v_def)=0 then
    raise exception 'Create RPC access insertion anchor missing';
  end if;
  v_def := replace(v_def,v_anchor,v_insert||v_anchor);
  execute v_def;

  v_def := pg_get_functiondef('private.ir_get_developer_test_character_templates(uuid)'::regprocedure);
  v_anchor := '  if exists (select 1 from public.characters c where c.owner_id = v_user_id) then';
  v_insert := E'  if not exists (\n    select 1 from public.developer_test_instance_access a\n    where a.instance_id = p_instance_id and a.user_id = v_user_id and a.is_active = true\n  ) then\n    return jsonb_build_object(''available'', false, ''templates'', ''[]''::jsonb);\n  end if;\n\n';
  if position(v_anchor in v_def)=0 then
    raise exception 'Getter access insertion anchor missing';
  end if;
  v_def := replace(v_def,v_anchor,v_insert||v_anchor);
  v_def := replace(v_def,'''instance_id'', v_instance.id,',E'''available'', true,\n    ''instance_id'', v_instance.id,');
  execute v_def;
end;
$migration$;