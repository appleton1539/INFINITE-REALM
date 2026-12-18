create or replace function private.ir_list_developer_test_players(p_instance_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_actor_role text;
  v_instance public.instances%rowtype;
  v_players jsonb;
begin
  if v_actor is null then
    raise exception 'Authentication required';
  end if;

  select p.role::text into v_actor_role
  from public.profiles p
  where p.id = v_actor;

  select i.* into v_instance
  from public.instances i
  where i.id = p_instance_id;

  if not found
     or v_instance.test_mode is not true
     or v_instance.visibility <> 'private'
     or v_instance.max_players <> 1
     or v_instance.status <> 'recruiting' then
    raise exception 'Developer test instance is unavailable for player listing';
  end if;

  if v_instance.gm_id <> v_actor
     and coalesce(v_actor_role, '') not in ('admin', 'super_admin') then
    raise exception 'Only the instance GM or an administrator can list test players';
  end if;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'user_id', u.id,
        'display_name', coalesce(nullif(btrim(p.display_name), ''), '未設定暱稱'),
        'email', u.email,
        'has_character', exists (
          select 1 from public.characters c where c.owner_id = u.id
        ),
        'created_at', u.created_at
      )
      order by coalesce(nullif(btrim(p.display_name), ''), u.email), u.created_at
    ),
    '[]'::jsonb
  )
  into v_players
  from auth.users u
  join public.profiles p on p.id = u.id
  where p.role::text = 'player';

  return v_players;
end;
$function$;

revoke all on function private.ir_list_developer_test_players(uuid) from public, anon;
grant execute on function private.ir_list_developer_test_players(uuid) to authenticated;

create or replace function public.list_developer_test_players(p_instance_id uuid)
returns jsonb
language sql
security invoker
set search_path = ''
as $function$
  select private.ir_list_developer_test_players(p_instance_id);
$function$;

revoke all on function public.list_developer_test_players(uuid) from public, anon;
grant execute on function public.list_developer_test_players(uuid) to authenticated;