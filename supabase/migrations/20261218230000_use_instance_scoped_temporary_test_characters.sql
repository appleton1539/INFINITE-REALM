-- Developer test characters are temporary, instance-scoped system characters.
-- They never become owned/formal characters and do not consume the one-character account limit.

alter table public.characters
  add column if not exists is_test_character boolean not null default false;

create index if not exists characters_test_character_idx
  on public.characters(id) where is_test_character = true;

drop policy if exists "test instance members read their temporary characters" on public.characters;
create policy "test instance members read their temporary characters"
on public.characters for select to authenticated
using (
  is_test_character = true
  and exists (
    select 1
    from public.instance_members m
    join public.instances i on i.id = m.instance_id
    where m.character_id = characters.id
      and m.user_id = (select auth.uid())
      and m.status in ('approved','active','joined')
      and i.test_mode = true
  )
);

create or replace function private.ir_validate_instance_member_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_instance public.instances%rowtype;
begin
  if auth.uid() is null or new.user_id <> auth.uid() then
    raise exception '只能替自己的帳號申請加入副本。' using errcode = '42501';
  end if;

  select * into v_instance
  from public.instances
  where id = new.instance_id
  for update;

  if not found or v_instance.status <> 'recruiting' then
    raise exception '此副本目前不開放加入。' using errcode = '22023';
  end if;

  if new.member_role <> 'player' then
    raise exception '副本席位必須使用玩家身分。' using errcode = '42501';
  end if;

  if v_instance.test_mode is true then
    if v_instance.visibility <> 'private' or v_instance.max_players <> 1
       or new.status <> 'approved' then
      raise exception '開發者測試副本只接受已授權的臨時測試角色。' using errcode = '42501';
    end if;
    if not exists (
      select 1 from public.developer_test_instance_access a
      where a.instance_id = new.instance_id
        and a.user_id = new.user_id
        and a.is_active = true
    ) then
      raise exception '此帳號尚未獲准參加開發者測試。' using errcode = '42501';
    end if;
    if not exists (
      select 1 from public.characters c
      where c.id = new.character_id
        and c.owner_id is null
        and c.is_test_character = true
        and c.status = 'active'
        and c.source_entry_id = v_instance.scenario_entry_id
    ) then
      raise exception '只能使用此測試副本提供的臨時測試角色。' using errcode = '42501';
    end if;
  else
    if private.ir_is_super_admin() then
      raise exception '最高管理員在正式副本中僅能以觀察員身分查看。' using errcode = '42501';
    end if;
    if new.status <> 'pending' then
      raise exception '一般副本申請必須先進入待審核狀態。' using errcode = '42501';
    end if;
    if v_instance.visibility <> 'public' and v_instance.gm_id <> auth.uid() then
      raise exception '此副本不開放公開申請。' using errcode = '42501';
    end if;
    if not exists (
      select 1 from public.characters c
      where c.id = new.character_id
        and c.owner_id = auth.uid()
        and c.status = 'active'
        and c.is_test_character = false
    ) then
      raise exception '只能使用自己已核准的正式角色申請。' using errcode = '42501';
    end if;
  end if;

  if (
    select count(*) from public.instance_members m
    where m.instance_id = new.instance_id
      and m.status in ('pending','approved','active','joined')
  ) >= v_instance.max_players then
    raise exception '副本玩家名額已滿。' using errcode = '22023';
  end if;

  return new;
end;
$function$;

revoke all on function private.ir_validate_instance_member_insert() from public, anon, authenticated;

create or replace function private.ir_create_developer_test_character(
  p_instance_id uuid,
  p_template_key text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_template public.instance_test_character_templates%rowtype;
  v_character_id uuid;
  v_member_id uuid;
  v_existing_name text;
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select i.* into v_instance
  from public.instances i
  where i.id = p_instance_id
  for update;

  if not found
     or v_instance.test_mode is not true
     or v_instance.visibility <> 'private'
     or v_instance.max_players <> 1
     or v_instance.status <> 'recruiting' then
    raise exception '此副本不是可加入的單人開發者測試副本。' using errcode = '22023';
  end if;

  if not exists (
    select 1 from public.developer_test_instance_access a
    where a.instance_id = p_instance_id
      and a.user_id = v_user_id
      and a.is_active = true
  ) then
    raise exception '此帳號尚未獲准參加開發者測試。' using errcode = '42501';
  end if;

  if v_instance.scenario_entry_id is null then
    raise exception '測試副本尚未綁定劇本。' using errcode = '22023';
  end if;

  select t.* into v_template
  from public.instance_test_character_templates t
  where t.scenario_entry_id = v_instance.scenario_entry_id
    and t.template_key = p_template_key
    and t.is_active = true;

  if not found then
    raise exception '所選測試角色範本不存在或已停用。' using errcode = '22023';
  end if;

  select coalesce(c.character_data->>'cname', c.character_data->>'name', '測試角色')
  into v_existing_name
  from public.instance_members m
  join public.characters c on c.id = m.character_id
  where m.instance_id = p_instance_id
    and m.user_id = v_user_id
    and m.member_role = 'player'
    and m.status in ('pending','approved','active','joined')
  limit 1;

  if found then
    return jsonb_build_object(
      'instance_id', p_instance_id,
      'character_name', v_existing_name,
      'status', 'approved',
      'already_joined', true,
      'test_mode', true,
      'reward_policy', 'none'
    );
  end if;

  if exists (
    select 1 from public.instance_members m
    where m.instance_id = p_instance_id
      and m.member_role = 'player'
      and m.status in ('pending','approved','active','joined')
  ) then
    raise exception '此單人測試副本的玩家席位已被占用。' using errcode = '23505';
  end if;

  insert into public.characters(
    owner_id, source_entry_id, status, character_data, portrait_path, is_npc, is_test_character
  )
  values (
    null,
    v_instance.scenario_entry_id,
    'active'::public.ir_character_status,
    v_template.character_data,
    null,
    false,
    true
  )
  returning id into v_character_id;

  insert into public.instance_members(
    instance_id, user_id, character_id, member_role, status, joined_at, reviewed_at, reviewed_by
  )
  values (
    p_instance_id, v_user_id, v_character_id, 'player', 'approved', now(), now(), v_instance.gm_id
  )
  returning id into v_member_id;

  return jsonb_build_object(
    'instance_id', p_instance_id,
    'membership_id', v_member_id,
    'character_id', v_character_id,
    'template_key', v_template.template_key,
    'character_name', v_template.display_name,
    'status', 'approved',
    'test_mode', true,
    'temporary_character', true,
    'reward_policy', 'none'
  );
end;
$function$;

create or replace function private.ir_get_developer_test_character_templates(p_instance_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_templates jsonb;
  v_existing_status text;
  v_existing_name text;
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select i.* into v_instance
  from public.instances i
  where i.id = p_instance_id;

  if not found
     or v_instance.test_mode is not true
     or v_instance.visibility <> 'private'
     or v_instance.max_players <> 1
     or v_instance.status <> 'recruiting' then
    raise exception '開發者測試副本目前不可加入。' using errcode = '22023';
  end if;

  select m.status, coalesce(c.character_data->>'cname', c.character_data->>'name', '測試角色')
  into v_existing_status, v_existing_name
  from public.instance_members m
  join public.characters c on c.id = m.character_id
  where m.instance_id = p_instance_id
    and m.user_id = v_user_id
    and m.member_role = 'player'
    and m.status in ('pending','approved','active','joined')
  order by m.joined_at desc
  limit 1;

  if found then
    return jsonb_build_object(
      'available', true,
      'instance_id', v_instance.id,
      'instance_title', v_instance.title,
      'membership_status', v_existing_status,
      'character_name', v_existing_name,
      'reward_policy', 'none',
      'templates', '[]'::jsonb
    );
  end if;

  if not exists (
    select 1 from public.developer_test_instance_access a
    where a.instance_id = p_instance_id
      and a.user_id = v_user_id
      and a.is_active = true
  ) then
    return jsonb_build_object('available', false, 'templates', '[]'::jsonb);
  end if;

  if exists (
    select 1 from public.instance_members m
    where m.instance_id = p_instance_id
      and m.member_role = 'player'
      and m.status in ('pending','approved','active','joined')
  ) then
    return jsonb_build_object('available', false, 'seat_occupied', true, 'templates', '[]'::jsonb);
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
    'available', true,
    'instance_id', v_instance.id,
    'instance_title', v_instance.title,
    'max_players', v_instance.max_players,
    'temporary_character', true,
    'reward_policy', 'none',
    'templates', coalesce(v_templates, '[]'::jsonb)
  );
end;
$function$;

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
  if v_actor is null then raise exception 'Authentication required' using errcode = '42501'; end if;
  if p_enabled is null then raise exception 'Access state is required' using errcode = '22023'; end if;

  select p.role::text into v_actor_role from public.profiles p where p.id = v_actor;
  select i.* into v_instance from public.instances i where i.id = p_instance_id for update;

  if not found or v_instance.test_mode is not true
     or v_instance.visibility <> 'private' or v_instance.max_players <> 1
     or v_instance.status <> 'recruiting' then
    raise exception '開發者測試副本目前不可管理授權。' using errcode = '22023';
  end if;

  if v_instance.gm_id <> v_actor
     and coalesce(v_actor_role,'') not in ('admin','super_admin') then
    raise exception '只有副本 GM 或管理員可以管理測試授權。' using errcode = '42501';
  end if;

  select p.role::text into v_target_role from public.profiles p where p.id = p_user_id;
  if v_target_role is null then raise exception '找不到指定帳號。' using errcode = '22023'; end if;

  insert into public.developer_test_instance_access(
    instance_id,user_id,is_active,granted_by,granted_at,updated_at
  )
  values(p_instance_id,p_user_id,p_enabled,v_actor,now(),now())
  on conflict(instance_id,user_id) do update
    set is_active=excluded.is_active, granted_by=excluded.granted_by, updated_at=now();

  return jsonb_build_object('instance_id',p_instance_id,'user_id',p_user_id,'is_active',p_enabled);
end;
$function$;

-- Keep the current instance GM authorized for self-testing; other accounts remain allowlist-controlled.
insert into public.developer_test_instance_access(instance_id,user_id,is_active,granted_by)
select i.id, i.gm_id, true, i.gm_id
from public.instances i
where i.id = '13b2168c-fd3f-45d8-9508-c75255b14a24'::uuid
  and i.test_mode = true
on conflict(instance_id,user_id) do update
set is_active = true, updated_at = now();

