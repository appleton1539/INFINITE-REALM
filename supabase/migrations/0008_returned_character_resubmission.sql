create or replace function private.ir_resubmit_returned_character(
 p_character_id uuid,
 p_title text,
 p_summary text,
 p_content_md text,
 p_character_data jsonb,
 p_portrait_path text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $ir_resubmit$
declare
 v_user_id uuid := auth.uid();
 v_entry_id uuid;
 v_version_id uuid;
 v_version_no integer;
 v_old_status public.ir_character_status;
 v_old_data jsonb;
begin
 if v_user_id is null then raise exception 'Authentication required'; end if;
 if nullif(trim(p_title),'') is null then raise exception 'Character name is required'; end if;
 if p_character_data is null or jsonb_typeof(p_character_data)<>'object' then
  raise exception 'Character data must be a JSON object';
 end if;
 if p_portrait_path is null
    or left(p_portrait_path,length(v_user_id::text)+1) <> v_user_id::text || '/' then
  raise exception 'A portrait uploaded to your own character folder is required';
 end if;
 if not exists (
  select 1 from storage.objects o
  where o.bucket_id='character-images' and o.name=p_portrait_path and o.owner_id=v_user_id::text
 ) then raise exception 'Portrait upload was not found or is not owned by this account'; end if;

 select c.source_entry_id,c.status,c.character_data
 into v_entry_id,v_old_status,v_old_data
 from public.characters c
 where c.id=p_character_id and c.owner_id=v_user_id
 for update;
 if not found then raise exception 'Character not found or not owned by this account'; end if;
 if v_old_status<>'returned'::public.ir_character_status then
  raise exception 'Only a returned character can be resubmitted';
 end if;
 if exists (select 1 from public.entry_versions v where v.entry_id=v_entry_id and v.status='review'::public.ir_status) then
  raise exception 'A character revision is already awaiting review';
 end if;

 select coalesce(max(case when v.version_label ~ '^v[0-9]+$'
  then substring(v.version_label from 2)::integer else 0 end),0)+1
 into v_version_no from public.entry_versions v where v.entry_id=v_entry_id;

 insert into public.entry_versions
  (entry_id,version_label,status,content_md,structured_data,created_by,change_summary)
 values (v_entry_id,'v'||v_version_no,'review'::public.ir_status,
  coalesce(p_content_md,''),p_character_data,v_user_id,'玩家依退回意見重新提交角色')
 returning id into v_version_id;

 update public.entries set title=trim(p_title),summary=coalesce(p_summary,''),updated_at=now()
 where id=v_entry_id and created_by=v_user_id;
 update public.characters set status='pending'::public.ir_character_status,
  character_data=p_character_data,portrait_path=p_portrait_path,updated_at=now()
 where id=p_character_id;

 insert into public.audit_logs(actor_id,action,table_name,record_id,before_data,after_data)
 values(v_user_id,'character_resubmitted','characters',p_character_id,
  jsonb_build_object('status',v_old_status,'character_data',v_old_data),
  jsonb_build_object('status','pending','version_id',v_version_id,'version_label','v'||v_version_no));
 return v_version_id;
end;
$ir_resubmit$;

revoke all on function private.ir_resubmit_returned_character(uuid,text,text,text,jsonb,text) from public,anon,authenticated;
grant execute on function private.ir_resubmit_returned_character(uuid,text,text,text,jsonb,text) to authenticated;

create or replace function public.resubmit_returned_character(
 p_character_id uuid,p_title text,p_summary text,p_content_md text,p_character_data jsonb,p_portrait_path text
)
returns uuid language sql security invoker set search_path = ''
as $ir_resubmit_api$
 select private.ir_resubmit_returned_character(p_character_id,p_title,p_summary,p_content_md,p_character_data,p_portrait_path);
$ir_resubmit_api$;
revoke all on function public.resubmit_returned_character(uuid,text,text,text,jsonb,text) from public,anon;
grant execute on function public.resubmit_returned_character(uuid,text,text,text,jsonb,text) to authenticated;
