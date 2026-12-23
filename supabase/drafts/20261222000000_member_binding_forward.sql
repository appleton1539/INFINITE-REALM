-- DRAFT ONLY. Review against the deployed schema before assigning a migration version.
-- No backfill or changes to existing player rows. Existing invalid bindings fail closed.
begin;

-- Existing temporary characters need a separately reviewed ownership backfill.
create table private.instance_test_character_owners (
  character_id uuid primary key references public.characters(id) on delete cascade,
  instance_id uuid not null references public.instances(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade
);
alter table private.instance_test_character_owners enable row level security;
revoke all on private.instance_test_character_owners from public, anon, authenticated;

-- Replace the older permissive test-character policies with scoped ownership checks.
drop policy if exists "test instance members read their temporary characters" on public.characters;
drop policy if exists "flow test members read their temporary characters" on public.characters;
create or replace function private.ir_can_read_scoped_test_character(p_character_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $function$
  select auth.uid() is not null and exists (
    select 1 from private.instance_test_character_owners o
    join public.characters c on c.id = o.character_id and c.test_instance_id = o.instance_id
    join public.instance_members m on m.character_id = c.id and m.instance_id = o.instance_id
      and m.user_id = o.user_id
    join public.instances i on i.id = m.instance_id
    where c.id = p_character_id and c.is_test_character and c.owner_id is null
      and o.user_id = auth.uid() and m.member_role = 'player'
      and m.status in ('approved','active','joined')
      and ((i.is_flow_test and not i.test_mode) or (i.test_mode and exists (
        select 1 from public.developer_test_instance_access a
        where a.instance_id = i.id and a.user_id = o.user_id and a.is_active
      )))
  );
$function$;
revoke all on function private.ir_can_read_scoped_test_character(uuid) from public, anon;
grant execute on function private.ir_can_read_scoped_test_character(uuid) to authenticated;
create policy "members read scoped test characters" on public.characters for select to authenticated
using (is_test_character and private.ir_can_read_scoped_test_character(id));

create or replace function private.ir_can_read_instance_character_portrait(p_path text)
returns boolean language sql stable security definer set search_path = ''
as $function$
  select auth.uid() is not null and exists (
    select 1 from public.characters c
    join public.instance_members target on target.character_id = c.id and target.member_role = 'player'
    join public.instances i on i.id = target.instance_id and i.status in ('recruiting','active')
    where c.portrait_path = p_path
      and ((not c.is_test_character and c.owner_id = target.user_id and not i.test_mode and not i.is_flow_test)
        or (c.is_test_character and (i.is_flow_test or i.test_mode)
          and c.owner_id is null and c.test_instance_id = i.id
          and exists (select 1 from private.instance_test_character_owners o
            where o.character_id = c.id and o.instance_id = i.id and o.user_id = target.user_id)))
      and ((i.gm_id = auth.uid() and target.status in ('pending','approved','active','joined'))
        or (target.status in ('approved','active','joined') and exists (
          select 1 from public.instance_members viewer where viewer.instance_id = i.id
            and viewer.user_id = auth.uid() and viewer.member_role = 'player'
            and viewer.status in ('pending','approved','active','joined')
        )))
  );
$function$;
revoke all on function private.ir_can_read_instance_character_portrait(text) from public, anon;
grant execute on function private.ir_can_read_instance_character_portrait(text) to authenticated;

-- All ordinary membership changes must use the existing SECURITY DEFINER RPCs.
drop policy if exists "gms review instance membership" on public.instance_members;
revoke update on public.instance_members from authenticated;

create or replace function private.ir_assert_member_character(
  p_instance_id uuid, p_user_id uuid, p_character_id uuid
)
returns void language plpgsql security definer set search_path = ''
as $function$
declare
  i public.instances%rowtype;
  c public.characters%rowtype;
begin
  select * into i from public.instances where id = p_instance_id;
  if not found then raise exception '副本不存在。' using errcode = '42501'; end if;
  select * into c from public.characters where id = p_character_id;
  if not found or c.status <> 'active' then
    raise exception '角色不存在或尚未核准。' using errcode = '42501';
  end if;
  if i.test_mode is true or i.is_flow_test is true then
    if not exists (select 1 from private.instance_test_character_owners o
      where o.character_id = p_character_id and o.instance_id = p_instance_id
        and o.user_id = p_user_id) then
      raise exception '測試角色不屬於此使用者與副本。' using errcode = '42501';
    end if;
  end if;
  if i.test_mode is true then
    if i.is_flow_test is true or i.visibility <> 'private' or i.max_players <> 1
       or c.is_test_character is not true or c.owner_id is not null
       or c.test_instance_id is distinct from i.id
       or not exists (
         select 1 from public.developer_test_instance_access a
         where a.instance_id = i.id and a.user_id = p_user_id and a.is_active
       ) then
      raise exception '開發者測試角色與副本或授權不符。' using errcode = '42501';
    end if;
  elsif i.is_flow_test is true then
    if c.is_test_character is not true or c.owner_id is not null
       or c.test_instance_id is distinct from i.id then
      raise exception '流程測試只能使用此副本專用角色。' using errcode = '42501';
    end if;
  else
    if c.is_test_character is not false or c.owner_id is distinct from p_user_id
       or c.test_instance_id is not null then
      raise exception '正式副本只能使用本人正式角色。' using errcode = '42501';
    end if;
  end if;
end;
$function$;
revoke all on function private.ir_assert_member_character(uuid,uuid,uuid) from public, anon, authenticated;

create or replace function private.ir_validate_member_binding_update()
returns trigger language plpgsql security definer set search_path = ''
as $function$
begin
  if new.instance_id is distinct from old.instance_id
     or new.user_id is distinct from old.user_id
     or new.member_role is distinct from old.member_role then
    raise exception '不可變更席位身份。' using errcode = '42501';
  end if;
  if new.character_id is distinct from old.character_id and (
    auth.uid() is distinct from old.user_id
    or not (
      (old.status in ('left','rejected','removed') and new.status = 'pending')
      or (old.status = 'approved' and new.status = 'approved' and exists (
        select 1 from public.instances i where i.id = old.instance_id
          and i.test_mode is true and i.status = 'recruiting'
      ))
    )
  ) then
    raise exception '只能由本人重新申請已結束的席位。' using errcode = '42501';
  end if;
  if new.status not in ('left','rejected','removed') then
    perform private.ir_assert_member_character(new.instance_id, new.user_id, new.character_id);
  end if;
  return new;
end;
$function$;
revoke all on function private.ir_validate_member_binding_update() from public, anon, authenticated;
drop trigger if exists ir_validate_member_binding_update on public.instance_members;
create trigger ir_validate_member_binding_update before update on public.instance_members
for each row execute function private.ir_validate_member_binding_update();

create or replace function private.ir_validate_instance_member_insert()
returns trigger language plpgsql security definer set search_path = ''
as $function$
declare
  i public.instances%rowtype;
begin
  if auth.uid() is null or new.user_id is distinct from auth.uid()
     or new.member_role <> 'player' then
    raise exception '只能建立自己的玩家席位。' using errcode = '42501';
  end if;
  select * into i from public.instances where id = new.instance_id for update;
  if not found or i.status <> 'recruiting' then
    raise exception '此副本目前不開放加入。' using errcode = '22023';
  end if;
  if i.test_mode is true then
    if new.status <> 'approved' then raise exception '測試席位狀態不符。' using errcode = '42501'; end if;
  elsif i.is_flow_test is true and i.gm_id = auth.uid() and new.status = 'approved' then
    if i.visibility <> 'public' then raise exception '流程測試副本必須公開。' using errcode = '42501'; end if;
  else
    if private.ir_is_super_admin() or new.status <> 'pending'
       or (i.visibility <> 'public' and i.gm_id <> auth.uid()) then
      raise exception '不可申請此席位。' using errcode = '42501';
    end if;
  end if;
  perform private.ir_assert_member_character(new.instance_id, new.user_id, new.character_id);
  if (select count(*) from public.instance_members m where m.instance_id = i.id
      and m.status in ('pending','approved','active','joined')) >= i.max_players then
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
    and c.is_test_character is true
    and c.test_instance_id = p_instance_id
    and c.owner_id is null
    and exists (select 1 from private.instance_test_character_owners o
      where o.character_id = c.id and o.instance_id = p_instance_id and o.user_id = v_user_id)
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
    owner_id, source_entry_id, status, character_data, portrait_path, is_npc, is_test_character, test_instance_id
  )
  values (
    null,
    null,
    'active'::public.ir_character_status,
    v_template.character_data,
    null,
    false,
    true,
    p_instance_id
  )
  returning id into v_character_id;
  insert into private.instance_test_character_owners(character_id,instance_id,user_id)
  values (v_character_id,p_instance_id,v_user_id);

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

create or replace function private.ir_apply_to_instance(
  p_instance_id uuid,
  p_character_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_member public.instance_members%rowtype;
  v_character_id uuid := p_character_id;
  v_character_name text;
  v_has_formal_character boolean;
  v_has_member boolean;
begin
  if v_user_id is null then
    raise exception '請先登入。' using errcode = '28000';
  end if;
  if private.ir_is_super_admin() then
    raise exception '最高管理員僅能以觀察員身分查看副本，不可申請玩家席位。' using errcode = '42501';
  end if;

  select * into v_instance
  from public.instances
  where id = p_instance_id
  for update;
  if not found
     or v_instance.gm_id = v_user_id
     or v_instance.status <> 'recruiting'
     or v_instance.visibility <> 'public' then
    raise exception '只有公開招募中的副本接受玩家報名。' using errcode = '42501';
  end if;
  if exists (
    select 1
    from public.instance_member_blocks b
    where b.instance_id = p_instance_id
      and b.user_id = v_user_id
  ) then
    raise exception '你已被此副本房主封鎖，無法重新加入。' using errcode = '42501';
  end if;

  if v_instance.is_flow_test is true and v_instance.test_mode is false then
    -- Flow tests always use an instance-scoped temporary character.
    v_has_formal_character := false;
  else
    select exists (
      select 1 from public.characters c
      where c.owner_id = v_user_id and c.status = 'active'
        and c.is_test_character = false
    ) into v_has_formal_character;
  end if;

  if v_has_formal_character then
    if v_character_id is null or not exists (
      select 1
      from public.characters c
      where c.id = v_character_id
        and c.owner_id = v_user_id
        and c.status = 'active'
        and c.is_test_character = false
    ) then
      raise exception '請選擇自己的已核准正式角色。' using errcode = '42501';
    end if;
  else
    if v_instance.is_flow_test is not true or v_instance.test_mode is true then
      raise exception '此副本需要正式角色才能報名。' using errcode = '42501';
    end if;
    if p_character_id is not null then
      raise exception '沒有正式角色時，流程測試副本會使用專屬臨時角色。' using errcode = '22023';
    end if;
  end if;

  select * into v_member
  from public.instance_members
  where instance_id = p_instance_id
    and user_id = v_user_id
  for update;
  v_has_member := found;
  if v_has_member and v_member.status in ('pending','approved','active','joined') then
    raise exception '你已在此副本報名或加入，請查看目前席位狀態。' using errcode = '23505';
  end if;

  if (
    select count(*) from public.instance_members m
    where m.instance_id = p_instance_id
      and m.status in ('pending','approved','active','joined')
  ) >= v_instance.max_players then
    raise exception '副本玩家名額已滿。' using errcode = '22023';
  end if;

  if not v_has_formal_character then
    if v_has_member
       and exists (
         select 1 from public.characters c
         where c.id = v_member.character_id
           and c.owner_id is null
           and c.is_test_character = true
           and c.test_instance_id = p_instance_id
           and c.status = 'active'
       ) then
      v_character_id := v_member.character_id;
    else
      insert into public.characters(
        owner_id, source_entry_id, status, character_data, portrait_path,
        is_npc, is_test_character, test_instance_id
      )
      values (
        null, null, 'active'::public.ir_character_status,
        jsonb_build_object(
          'cname', '臨時測試玩家',
          'ctitle', '流程測試角色',
          'crace', '人類',
          'cclass', '測試角色',
          'attributes', jsonb_build_object(
            'STR', 10, 'DEX', 10, 'CON', 10, 'INT', 10,
            'WIS', 10, 'CHA', 10, 'WIL', 10, 'LUK', 8
          ),
          'derived_stats', jsonb_build_object(
            'max_hp', 70, 'current_hp', 70,
            'max_mp', 60, 'current_mp', 60,
            'dead', false, 'incapacitated', false, 'death_threshold', -10
          ),
          'ruleNote', '僅供此流程測試副本使用的臨時測試角色。'
        ),
        null, false, true, p_instance_id
      )
      returning id into v_character_id;
      insert into private.instance_test_character_owners(character_id,instance_id,user_id)
      values (v_character_id,p_instance_id,v_user_id);
    end if;
  end if;

  if v_has_member then
    update public.instance_members
    set character_id = v_character_id,
        status = 'pending',
        joined_at = now(),
        reviewed_at = null,
        reviewed_by = null
    where id = v_member.id
    returning * into v_member;
  else
    insert into public.instance_members(
      instance_id, user_id, character_id, member_role, status
    )
    values (p_instance_id, v_user_id, v_character_id, 'player', 'pending')
    returning * into v_member;
  end if;

  select coalesce(c.character_data->>'cname', c.character_data->>'name', '未命名角色')
  into v_character_name
  from public.characters c
  where c.id = v_character_id;

  return jsonb_build_object(
    'instance_id', p_instance_id,
    'membership_id', v_member.id,
    'character_id', v_character_id,
    'character_name', coalesce(v_character_name, '未命名角色'),
    'status', 'pending',
    'character_source', case when v_has_formal_character then 'account' else 'temporary_test' end
  );
end;
$function$;

create or replace function private.ir_add_flow_test_instance_player(p_instance_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_member public.instance_members%rowtype;
  v_character_id uuid;
  v_character_name text := '測試角色';
begin
  if v_user_id is null then
    raise exception '請先登入。' using errcode = '28000';
  end if;

  select * into v_instance
  from public.instances
  where id = p_instance_id
  for update;

  if not found
     or v_instance.gm_id <> v_user_id
     or v_instance.is_flow_test is not true
     or v_instance.test_mode is true
     or v_instance.visibility <> 'public'
     or v_instance.status <> 'recruiting' then
    raise exception '只有招募中的流程測試副本建立者可以建立測試玩家。' using errcode = '42501';
  end if;

  select * into v_member
  from public.instance_members
  where instance_id = p_instance_id
    and user_id = v_user_id
  for update;

  if found then
    if v_member.status in ('approved','left','rejected','removed') and exists (
      select 1 from public.characters c
      where c.id = v_member.character_id and c.is_test_character is true
        and c.owner_id is null and c.test_instance_id = p_instance_id
        and c.status = 'active'
        and exists (select 1 from private.instance_test_character_owners o
          where o.character_id = c.id and o.instance_id = p_instance_id and o.user_id = v_user_id)
    ) then
      if exists (select 1 from public.instance_member_blocks b
        where b.instance_id = p_instance_id and b.user_id = v_user_id) then
        raise exception '此帳號已被封鎖。' using errcode = '42501';
      end if;
      if v_member.status <> 'approved' then
        if (select count(*) from public.instance_members m where m.instance_id = p_instance_id
          and m.status in ('pending','approved','active','joined')) >= v_instance.max_players then
          raise exception '副本玩家名額已滿。' using errcode = '22023';
        end if;
        update public.instance_members set status = 'approved', joined_at = now(),
          reviewed_at = now(), reviewed_by = v_user_id where id = v_member.id
          returning * into v_member;
      end if;
      return jsonb_build_object('instance_id', p_instance_id,
        'membership_id', v_member.id, 'character_id', v_member.character_id,
        'character_source', 'temporary_test', 'status', v_member.status);
    end if;
    raise exception '既有席位需人工確認，未替換角色。' using errcode = '42501';
  end if;

  if not found and (
    select count(*) from public.instance_members m
    where m.instance_id = p_instance_id
      and m.status in ('pending','approved','active','joined')
  ) >= v_instance.max_players then
    raise exception '副本玩家名額已滿。' using errcode = '22023';
  end if;

  insert into public.characters(
    owner_id, source_entry_id, status, character_data, portrait_path,
    is_npc, is_test_character, test_instance_id
  )
  values (
    null, null, 'active'::public.ir_character_status,
    jsonb_build_object(
      'cname', '測試角色',
      'ctitle', '臨時測試玩家',
      'crace', '人類',
      'cclass', '測試角色',
      'attributes', jsonb_build_object(
        'STR', 10, 'DEX', 10, 'CON', 10, 'INT', 10,
        'WIS', 10, 'CHA', 10, 'WIL', 10, 'LUK', 8
      ),
      'derived_stats', jsonb_build_object(
        'max_hp', 70, 'current_hp', 70,
        'max_mp', 60, 'current_mp', 60,
        'dead', false, 'incapacitated', false, 'death_threshold', -10
      ),
      'ruleNote', '僅供此流程測試副本使用的臨時測試角色。'
    ),
    null, false, true, p_instance_id
  )
  returning id into v_character_id;
  insert into private.instance_test_character_owners(character_id,instance_id,user_id)
  values (v_character_id,p_instance_id,v_user_id);

  if v_member.id is not null then
    update public.instance_members
    set character_id = v_character_id,
        member_role = 'player',
        status = 'approved',
        joined_at = coalesce(joined_at, now()),
        reviewed_at = now(),
        reviewed_by = v_user_id
    where id = v_member.id;
  else
    insert into public.instance_members(
      instance_id, user_id, character_id, member_role, status,
      joined_at, reviewed_at, reviewed_by
    )
    values (
      p_instance_id, v_user_id, v_character_id, 'player', 'approved',
      now(), now(), v_user_id
    )
    returning * into v_member;
  end if;

  return jsonb_build_object(
    'instance_id', p_instance_id,
    'membership_id', v_member.id,
    'character_id', v_character_id,
    'character_name', v_character_name,
    'character_source', 'temporary_test',
    'status', 'approved'
  );
end;
$function$;

create or replace function private.ir_get_instance_room_roster(p_instance_id uuid)
returns table(
  member_id uuid,
  player_name text,
  member_status text,
  is_self boolean,
  character_data jsonb
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_is_gm boolean;
begin
  if v_user_id is null then
    raise exception '請先登入。' using errcode = '28000';
  end if;

  select exists (
    select 1
    from public.instances i
    where i.id = p_instance_id
      and i.gm_id = v_user_id
      and i.status in ('draft','recruiting','active')
  ) into v_is_gm;

  if not v_is_gm and not exists (
    select 1
    from public.instances i
    where i.id = p_instance_id
      and i.status in ('draft','recruiting','active')
      and exists (
        select 1
        from public.instance_members m
        where m.instance_id = i.id
          and m.user_id = v_user_id
          and m.member_role = 'player'
          and m.status in ('pending','approved','active','joined')
      )
  ) then
    raise exception '你目前沒有權限查看此副本房間。' using errcode = '42501';
  end if;

  return query
  select m.id,
         coalesce(nullif(btrim(p.display_name), ''), '未設定暱稱'),
         m.status,
         m.user_id = v_user_id,
         case when v_is_gm or m.user_id = v_user_id then
         jsonb_strip_nulls(jsonb_build_object(
           'cname', coalesce(c.character_data->>'cname', c.character_data->>'name', c.character_data->>'character_name'),
           'ctitle', coalesce(c.character_data->>'ctitle', c.character_data->>'title'),
           'crace', coalesce(c.character_data->>'crace', c.character_data->>'race'),
           'cclass', coalesce(c.character_data->>'cclass', c.character_data->>'class'),
           'cgender', coalesce(c.character_data->>'cgender', c.character_data->>'gender'),
           'cage', coalesce(c.character_data->>'cage', c.character_data->>'age'),
           'corigin', coalesce(c.character_data->>'corigin', c.character_data->>'origin'),
           'cappearance', coalesce(c.character_data->>'cappearance', c.character_data->>'appearance'),
           'cbackground', coalesce(c.character_data->>'cbackground', c.character_data->>'background'),
           'attributes', c.character_data->'attributes',
           'derived_stats', c.character_data->'derived_stats',
           'known_skills', coalesce(c.character_data->'known_skills', c.character_data->'skills'),
           'known_spells', coalesce(c.character_data->'known_spells', c.character_data->'spells'),
           'known_passives', coalesce(c.character_data->'known_passives', c.character_data->'passives'),
           'cskills', c.character_data->'cskills',
           'cgear', coalesce(c.character_data->'cgear', c.character_data->'gear'),
           'portrait_path', c.portrait_path,
           'is_test_character', c.is_test_character
         )) else jsonb_strip_nulls(jsonb_build_object(
           'cname', coalesce(c.character_data->>'cname', c.character_data->>'name', c.character_data->>'character_name'),
           'ctitle', coalesce(c.character_data->>'ctitle', c.character_data->>'title'),
           'portrait_path', c.portrait_path
         )) end
  from public.instance_members m
  left join public.characters c on c.id = m.character_id
    and exists (
      select 1 from public.instances binding_instance
      where binding_instance.id = m.instance_id and (
        (binding_instance.test_mode is true and c.is_test_character is true
         and c.owner_id is null and c.test_instance_id = m.instance_id
         and exists (select 1 from private.instance_test_character_owners o
           where o.character_id = c.id and o.instance_id = m.instance_id and o.user_id = m.user_id)
         and exists (select 1 from public.developer_test_instance_access a
                     where a.instance_id = m.instance_id and a.user_id = m.user_id and a.is_active))
        or (binding_instance.test_mode is false and binding_instance.is_flow_test is true
            and c.is_test_character is true and c.owner_id is null and c.test_instance_id = m.instance_id
            and exists (select 1 from private.instance_test_character_owners o
              where o.character_id = c.id and o.instance_id = m.instance_id and o.user_id = m.user_id))
        or (binding_instance.test_mode is false and binding_instance.is_flow_test is false
            and c.is_test_character is false and c.owner_id = m.user_id and c.test_instance_id is null)
      )
    )
  left join public.profiles p on p.id = m.user_id
  where m.instance_id = p_instance_id
    and m.member_role = 'player'
    and not exists (
      select 1
      from public.instance_member_blocks b
      where b.instance_id = m.instance_id
        and b.user_id = m.user_id
    )
    and (
      (v_is_gm and m.status in ('pending','approved','active','joined'))
      or m.status in ('approved','active','joined')
      or (m.user_id = v_user_id and m.status = 'pending')
    )

  union all

  select b.id,
         coalesce(nullif(btrim(p.display_name), ''), '未設定暱稱'),
         'blocked'::text,
         false,
         null::jsonb
  from public.instance_member_blocks b
  left join public.profiles p on p.id = b.user_id
  where v_is_gm
    and b.instance_id = p_instance_id

  order by 3, 2, 1;
end;
$function$;

create or replace function private.ir_apply_to_flow_test_instance(p_instance_id uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $function$
begin
  if not exists (select 1 from public.instances i where i.id = p_instance_id
    and i.is_flow_test and not i.test_mode and i.visibility = 'public') then
    raise exception '此副本不是流程測試副本。' using errcode = '42501';
  end if;
  return private.ir_apply_to_instance(p_instance_id, null);
end;
$function$;
revoke all on function private.ir_apply_to_flow_test_instance(uuid) from public, anon;
grant execute on function private.ir_apply_to_flow_test_instance(uuid) to authenticated;

create or replace function private.ir_select_developer_test_character(
  p_instance_id uuid, p_template_key text
)
returns jsonb language plpgsql security definer set search_path = ''
as $function$
declare
  actor uuid := auth.uid();
  i public.instances%rowtype;
  m public.instance_members%rowtype;
  t public.instance_test_character_templates%rowtype;
  new_id uuid;
begin
  if actor is null then raise exception '請先登入。' using errcode = '42501'; end if;
  select * into i from public.instances where id = p_instance_id for update;
  if not found or i.test_mode is not true or i.is_flow_test is true
     or i.visibility <> 'private' or i.max_players <> 1 or i.status <> 'recruiting'
     or not exists (select 1 from public.developer_test_instance_access a
       where a.instance_id = p_instance_id and a.user_id = actor and a.is_active) then
    raise exception '只有獲授權者可在招募期間選擇測試角色。' using errcode = '42501';
  end if;
  select * into m from public.instance_members
    where instance_id = p_instance_id and user_id = actor for update;
  if not found or m.status <> 'approved' then
    raise exception '請先完成此副本的測試席位建立。' using errcode = '42501';
  end if;
  perform private.ir_assert_member_character(m.instance_id, m.user_id, m.character_id);
  select * into t from public.instance_test_character_templates
    where scenario_entry_id = i.scenario_entry_id and template_key = p_template_key and is_active;
  if not found then raise exception '測試範本不存在。' using errcode = '22023'; end if;
  -- Preserve the previous temporary character and all formal character data.
  insert into public.characters(owner_id, source_entry_id, status, character_data,
    portrait_path, is_npc, is_test_character, test_instance_id)
  values (null, null, 'active'::public.ir_character_status, t.character_data,
    null, false, true, p_instance_id) returning id into new_id;
  insert into private.instance_test_character_owners(character_id,instance_id,user_id)
    values (new_id,p_instance_id,actor);
  update public.instance_members set character_id = new_id where id = m.id;
  return jsonb_build_object('instance_id', p_instance_id, 'character_id', new_id,
    'character_name', t.display_name);
end;
$function$;
revoke all on function private.ir_select_developer_test_character(uuid,text) from public, anon;
grant execute on function private.ir_select_developer_test_character(uuid,text) to authenticated;
create or replace function public.select_developer_test_character(
  p_instance_id uuid, p_template_key text
)
returns jsonb language sql security invoker set search_path = ''
as $function$
  select private.ir_select_developer_test_character(p_instance_id,p_template_key);
$function$;
revoke all on function public.select_developer_test_character(uuid,text) from public, anon;
grant execute on function public.select_developer_test_character(uuid,text) to authenticated;

-- Existing RPC wrappers retain their signatures and grants.
-- Rollback requires a separately reviewed migration; never restore broad UPDATE grants blindly.
commit;
