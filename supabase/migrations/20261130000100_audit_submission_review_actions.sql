-- Record administrator approval and return actions in audit_logs.
-- The existing portrait RPC already writes its own audit row; this migration
-- deliberately limits this trigger to review status transitions to avoid duplicates.

CREATE OR REPLACE FUNCTION private.ir_sync_character_review_status()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
declare
 v_actor_id uuid := coalesce(new.reviewed_by, auth.uid());
 v_action text;
begin
 if old.status is distinct from new.status and old.status='review' and new.status='published' then
  update public.characters c
  set status='active',
      approved_at=coalesce(new.published_at,now()),
      approved_by=new.published_by,
      updated_at=now()
  from public.entries e
  where c.source_entry_id=e.id and e.id=new.entry_id and e.category='characters';

  v_action := 'submission_approved';
 elsif old.status='review' and new.status='draft' then
  update public.characters c
  set status='returned',updated_at=now()
  from public.entries e
  where c.source_entry_id=e.id and e.id=new.entry_id and e.category='characters';

  v_action := 'submission_returned';
 end if;

 if v_action is not null then
  insert into public.audit_logs(actor_id,action,table_name,record_id,before_data,after_data)
  values(
   v_actor_id,
   v_action,
   'entry_versions',
   new.id,
   jsonb_build_object('status',old.status,'entry_id',old.entry_id),
   jsonb_build_object('status',new.status,'entry_id',new.entry_id,'change_summary',new.change_summary)
  );
 end if;
 return new;
end;
$function$;
