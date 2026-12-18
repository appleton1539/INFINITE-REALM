create or replace function private.ir_get_developer_test_character_templates(p_instance_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_user_role text;
  v_templates jsonb;
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;

  select p.role::text into v_user_role
  from public.profiles p
  where p.id = v_user_id;

  if v_user_role is distinct from 'player' then
    raise exception 'Only normal player accounts can access this developer test';
  end if;

  select i.* into v_instance
  from public.instances i
  where i.id = p_instance_id;

  if not found
     or v_instance.test_mode is not true
     or v_instance.visibility <> 'private'
     or v_instance.max_players <> 1
     or v_instance.status <> 'recruiting'
     or v_instance.gm_id = v_user_id then
    raise exception 'Developer test instance is unavailable';
  end if;

  if exists (select 1 from public.characters c where c.owner_id = v_user_id) then
    raise exception 'This account already owns a character; use a fresh player test account';
  end if;

  if exists (
    select 1 from public.instance_members m
    where m.instance_id = p_instance_id
      and m.member_role = 'player'
      and m.status in ('pending','approved')
  ) then
    raise exception 'The single player seat is already occupied';
  end if;

  select jsonb_agg(
    jsonb_build_object(
      'template_key', t.template_key,
      'display_name', t.display_name,
      'role_title', t.role_title,
      'description', t.description,
      'test_focus', t.test_focus,
      'attributes', t.character_data->'attributes',
      'max_hp', t.character_data->'derived_stats'->'max_hp',
      'max_mp', t.character_data->'derived_stats'->'max_mp'
    )
    order by t.display_name
  )
  into v_templates
  from public.instance_test_character_templates t
  where t.scenario_entry_id = v_instance.scenario_entry_id
    and t.is_active = true;

  return jsonb_build_object(
    'instance_id', v_instance.id,
    'instance_title', v_instance.title,
    'max_players', v_instance.max_players,
    'reward_policy', 'none',
    'templates', coalesce(v_templates, '[]'::jsonb)
  );
end;
$function$;

revoke all on function private.ir_get_developer_test_character_templates(uuid) from public, anon;
grant execute on function private.ir_get_developer_test_character_templates(uuid) to authenticated;

create or replace function public.get_developer_test_character_templates(p_instance_id uuid)
returns jsonb
language sql
security invoker
set search_path = ''
as $function$
  select private.ir_get_developer_test_character_templates(p_instance_id);
$function$;

revoke all on function public.get_developer_test_character_templates(uuid) from public, anon;
grant execute on function public.get_developer_test_character_templates(uuid) to authenticated;

update public.instances
set status='recruiting', updated_at=now()
where id='13b2168c-fd3f-45d8-9508-c75255b14a24'::uuid
  and test_mode=true
  and visibility='private'
  and max_players=1
  and status='draft';