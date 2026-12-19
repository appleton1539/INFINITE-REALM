-- Keep the profile role column strongly typed as public.ir_role.
-- The RPC accepts text from PostgREST, so cast only after validating the enum labels.

create or replace function private.admin_set_profile_role(p_user_id uuid, p_role text)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_new_role public.ir_role;
begin
  if v_actor is null then
    raise exception '請先登入。' using errcode = '28000';
  end if;

  if p_role is null or p_role not in ('player','gm','admin','super_admin') then
    raise exception '不支援的帳號身分。' using errcode = '22023';
  end if;

  if p_user_id is null then
    raise exception '缺少指定帳號。' using errcode = '22023';
  end if;

  if p_user_id = v_actor then
    raise exception '為避免管理權限意外中斷，不能在此修改自己的身分。' using errcode = '22023';
  end if;

  if not exists (
    select 1 from public.profiles
    where id = v_actor and role = 'super_admin'::public.ir_role
  ) then
    raise exception '只有最高管理者可以調整帳號身分。' using errcode = '42501';
  end if;

  v_new_role := p_role::public.ir_role;

  update public.profiles
  set role = v_new_role
  where id = p_user_id;

  if not found then
    raise exception '找不到指定帳號。' using errcode = 'P0002';
  end if;
end;
$function$;

revoke all on function private.admin_set_profile_role(uuid,text) from public, anon;
grant execute on function private.admin_set_profile_role(uuid,text) to authenticated;
