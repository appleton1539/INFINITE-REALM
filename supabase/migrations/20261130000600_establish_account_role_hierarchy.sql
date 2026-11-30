-- Establish four account tiers while preserving the sole existing administrator.
do $$
declare
  v_admins integer;
  v_super_admins integer;
begin
  select count(*) into v_admins from public.profiles where role='admin';
  select count(*) into v_super_admins from public.profiles where role='super_admin';
  if v_super_admins = 0 and v_admins = 1 then
    update public.profiles set role='super_admin' where role='admin';
  elsif not (v_super_admins = 1 and v_admins = 0) then
    raise exception 'Role migration stopped: expected exactly one existing admin and no super_admin, or an already migrated single super_admin.';
  end if;
end $$;

create or replace function private.ir_is_super_admin()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'super_admin');
$$;

create or replace function private.ir_is_admin()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('admin','super_admin'));
$$;

create or replace function private.ir_is_gm()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'gm');
$$;

create or replace function private.ir_is_gm_or_admin()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('gm','admin','super_admin'));
$$;

create or replace function private.ir_protect_profile_role_changes()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if new.role is distinct from old.role and not private.ir_is_super_admin() then
    raise exception 'Only a super administrator may change account roles.' using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists ir_protect_profile_role_changes on public.profiles;
create trigger ir_protect_profile_role_changes
before update of role on public.profiles
for each row execute function private.ir_protect_profile_role_changes();

revoke all on function private.ir_is_super_admin() from public, anon;
revoke all on function private.ir_is_admin() from public, anon;
revoke all on function private.ir_is_gm() from public, anon;
revoke all on function private.ir_is_gm_or_admin() from public, anon;
revoke all on function private.ir_protect_profile_role_changes() from public, anon, authenticated;
grant execute on function private.ir_is_super_admin() to authenticated;
grant execute on function private.ir_is_admin() to authenticated;
grant execute on function private.ir_is_gm() to authenticated;
grant execute on function private.ir_is_gm_or_admin() to authenticated;
