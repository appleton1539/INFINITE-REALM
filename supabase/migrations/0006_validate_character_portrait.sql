-- Require the uploaded Storage object to exist and belong to the submitting account.
create or replace function private.ir_submit_character_with_version(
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
as $ir_submit_character$
declare
 v_user_id uuid := auth.uid();
 v_entry_id uuid;
 v_character_id uuid;
begin
 if v_user_id is null then
  raise exception 'Authentication required';
 end if;
 if nullif(trim(p_title), '') is null then
  raise exception 'Character name is required';
 end if;
 if p_portrait_path is null
    or left(p_portrait_path, length(v_user_id::text) + 1) <> v_user_id::text || '/' then
  raise exception 'A portrait uploaded to your own character folder is required';
 end if;
 if not exists (
  select 1 from storage.objects o
  where o.bucket_id = 'character-images'
    and o.name = p_portrait_path
    and o.owner_id = v_user_id::text
 ) then
  raise exception 'Portrait upload was not found or is not owned by this account';
 end if;
 if p_character_data is null or jsonb_typeof(p_character_data) <> 'object' then
  raise exception 'Character data must be a JSON object';
 end if;
 if exists (select 1 from public.characters c where c.owner_id = v_user_id) then
  raise exception 'This account already has a character. A second character slot is not allowed.';
 end if;

 insert into public.entries(category, slug, title, summary, tags, created_by)
 values ('characters'::public.ir_category, 'character-' || gen_random_uuid()::text,
         trim(p_title), coalesce(p_summary, ''), array['characters']::text[], v_user_id)
 returning id into v_entry_id;

 insert into public.entry_versions
  (entry_id, version_label, status, content_md, structured_data, created_by, change_summary)
 values (v_entry_id, 'v1', 'review'::public.ir_status,
         coalesce(p_content_md, ''), p_character_data, v_user_id, '角色首次投稿');

 insert into public.characters(owner_id, source_entry_id, status, character_data, portrait_path)
 values (v_user_id, v_entry_id, 'pending'::public.ir_character_status, p_character_data, p_portrait_path)
 returning id into v_character_id;

 return v_character_id;
end;
$ir_submit_character$;
