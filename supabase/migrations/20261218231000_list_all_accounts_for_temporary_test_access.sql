-- Test access is independent of formal character ownership. Include every registered account role.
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
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select p.role::text into v_actor_role
  from public.profiles p where p.id = v_actor;

  select i.* into v_instance
  from public.instances i where i.id = p_instance_id;

  if not found or v_instance.test_mode is not true
     or v_instance.visibility <> 'private' or v_instance.max_players <> 1
     or v_instance.status <> 'recruiting' then
    raise exception '開發者測試副本目前不可管理授權。' using errcode = '22023';
  end if;

  if v_instance.gm_id <> v_actor
     and coalesce(v_actor_role, '') not in ('admin', 'super_admin') then
    raise exception '只有副本 GM 或管理員可以查看測試授權名單。' using errcode = '42501';
  end if;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'user_id', u.id,
        'display_name', coalesce(nullif(btrim(p.display_name), ''), '未設定暱稱'),
        'email', u.email,
        'account_role', p.role::text,
        'has_character', exists (
          select 1 from public.characters c
          where c.owner_id = u.id and c.is_test_character = false
        ),
        'is_authorized', exists (
          select 1 from public.developer_test_instance_access a
          where a.instance_id = p_instance_id
            and a.user_id = u.id
            and a.is_active = true
        ),
        'created_at', u.created_at
      )
      order by coalesce(nullif(btrim(p.display_name), ''), u.email), u.created_at
    ),
    '[]'::jsonb
  )
  into v_players
  from auth.users u
  join public.profiles p on p.id = u.id;

  return v_players;
end;
$function$;

