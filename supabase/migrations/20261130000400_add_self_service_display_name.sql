-- Allow authenticated users to change only their own display name.
-- The function never accepts a user ID and never changes account roles.
create or replace function public.update_my_display_name(p_display_name text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_name text := nullif(btrim(p_display_name), '');
begin
  if v_user_id is null then
    raise exception '請先登入。' using errcode = '28000';
  end if;
  if v_name is null then
    raise exception '暱稱不可空白。' using errcode = '22023';
  end if;
  if char_length(v_name) < 2 or char_length(v_name) > 24 then
    raise exception '暱稱長度須為 2 至 24 個字元。' using errcode = '22023';
  end if;

  update public.profiles
     set display_name = v_name
   where id = v_user_id;

  if not found then
    raise exception '找不到帳號個人資料。' using errcode = 'P0002';
  end if;

  return v_name;
end;
$$;

revoke all on function public.update_my_display_name(text) from public, anon;
grant execute on function public.update_my_display_name(text) to authenticated;
