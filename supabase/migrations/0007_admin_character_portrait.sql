-- Highest-admin-only official character portrait replacement with an audit trail.
create or replace function private.ir_admin_update_character_portrait(
 p_character_id uuid,
 p_portrait_path text,
 p_reason text
)
returns void
language plpgsql
security definer
set search_path = ''
as $ir_admin_portrait$
declare
 v_admin_id uuid := auth.uid();
 v_old_path text;
begin
 if v_admin_id is null or not private.ir_is_admin() then
  raise exception 'Administrator permission required';
 end if;
 if nullif(trim(p_reason),'') is null then
  raise exception 'A reason is required for portrait changes';
 end if;
 if p_portrait_path is null
    or left(p_portrait_path,length(v_admin_id::text)+1) <> v_admin_id::text || '/' then
  raise exception 'The new portrait must be uploaded to the administrator account folder';
 end if;
 if not exists (
  select 1 from storage.objects o
  where o.bucket_id='character-images'
    and o.name=p_portrait_path
    and o.owner_id=v_admin_id::text
 ) then
  raise exception 'The uploaded portrait does not exist or is not owned by this administrator';
 end if;
 select c.portrait_path into v_old_path
 from public.characters c
 where c.id=p_character_id
 for update;
 if not found then
  raise exception 'Character not found';
 end if;

 update public.characters
 set portrait_path=p_portrait_path,
     character_data=jsonb_set(
       coalesce(character_data,'{}'::jsonb),
       '{portrait}',
       jsonb_build_object('bucket','character-images','path',p_portrait_path),
       true
     ),
     updated_at=now()
 where id=p_character_id;

 insert into public.audit_logs(actor_id,action,table_name,record_id,before_data,after_data)
 values(
  v_admin_id,
  'character_portrait_changed',
  'characters',
  p_character_id,
  jsonb_build_object('portrait_path',v_old_path),
  jsonb_build_object('portrait_path',p_portrait_path,'reason',trim(p_reason))
 );
end;
$ir_admin_portrait$;
revoke all on function private.ir_admin_update_character_portrait(uuid,text,text) from public,anon;
grant execute on function private.ir_admin_update_character_portrait(uuid,text,text) to authenticated;

create or replace function public.admin_update_character_portrait(
 p_character_id uuid,
 p_portrait_path text,
 p_reason text
)
returns void
language sql
security invoker
set search_path = ''
as $ir_admin_portrait_api$
 select private.ir_admin_update_character_portrait(p_character_id,p_portrait_path,p_reason);
$ir_admin_portrait_api$;
revoke all on function public.admin_update_character_portrait(uuid,text,text) from public,anon;
grant execute on function public.admin_update_character_portrait(uuid,text,text) to authenticated;
