-- Public Data API wrapper; the privileged implementation remains in the private schema.
create or replace function public.submit_character_with_version(
 p_title text,
 p_summary text,
 p_content_md text,
 p_character_data jsonb,
 p_portrait_path text
)
returns uuid
language sql
security invoker
set search_path = ''
as $ir_submit_character_api$
 select private.ir_submit_character_with_version(
  p_title,p_summary,p_content_md,p_character_data,p_portrait_path
 );
$ir_submit_character_api$;

revoke all on function public.submit_character_with_version(text,text,text,jsonb,text) from public,anon;
grant execute on function public.submit_character_with_version(text,text,text,jsonb,text) to authenticated;
