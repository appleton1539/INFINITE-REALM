create or replace function private.ir_block_test_currency_rewards()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.instance_id is not null
     and exists (
       select 1 from public.instances i
       where i.id = new.instance_id and i.test_mode = true
     ) then
    raise exception '開發者測試副本禁止產生任何副本關聯貨幣交易。'
      using errcode = '42501';
  end if;
  return new;
end;
$$;
