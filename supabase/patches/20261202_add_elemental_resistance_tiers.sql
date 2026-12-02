-- Elemental resistance tiers and trusted calculator.
create table if not exists private.elemental_resistance_tiers (
  tier_key text primary key,
  tier_name text not null,
  resistance_percent numeric(5,2) not null,
  damage_multiplier numeric(5,4) generated always as (1 - resistance_percent / 100) stored,
  sort_order integer not null unique,
  constraint elemental_resistance_tier_key_chk check (tier_key in ('weak','normal','resistant','strong','immune')),
  constraint elemental_resistance_percent_chk check (resistance_percent >= 0 and resistance_percent <= 100),
  constraint elemental_resistance_name_nonblank_chk check (length(btrim(tier_name)) > 0)
);
alter table private.elemental_resistance_tiers enable row level security;
revoke all on table private.elemental_resistance_tiers from public, anon, authenticated;
insert into private.elemental_resistance_tiers (tier_key,tier_name,resistance_percent,sort_order)
values ('weak','弱抗',25,1),('normal','普通',0,2),('resistant','抗性',50,3),('strong','強抗',75,4),('immune','免疫',100,5)
on conflict (tier_key) do update set tier_name=excluded.tier_name,resistance_percent=excluded.resistance_percent,sort_order=excluded.sort_order;

create or replace function private.ir_calculate_elemental_resistance(p_character_data jsonb,p_element text,p_raw_damage numeric)
returns jsonb language plpgsql stable security definer set search_path = ''
as $function$
declare v_tier_key text; v_tier private.elemental_resistance_tiers%rowtype; v_resisted numeric; v_remaining numeric;
begin
 if p_character_data is null or jsonb_typeof(p_character_data) <> 'object' then raise exception '角色資料必須是 JSON object。'; end if;
 if nullif(btrim(p_element),'') is null then raise exception '元素類型不可為空。'; end if;
 if p_raw_damage is null or p_raw_damage < 0 or p_raw_damage > 1000000 then raise exception '原始傷害必須介於 0 至 1000000。'; end if;
 v_tier_key := coalesce(nullif(lower(btrim(p_character_data #>> array['resistances','elements',lower(btrim(p_element))])), ''),'normal');
 select * into v_tier from private.elemental_resistance_tiers where tier_key=v_tier_key;
 if not found then raise exception '角色的元素抗性階級無效：%', v_tier_key; end if;
 v_resisted := p_raw_damage * v_tier.resistance_percent / 100;
 v_remaining := p_raw_damage - v_resisted;
 return jsonb_build_object('element',lower(btrim(p_element)),'tier',v_tier.tier_key,'resistance_percent',v_tier.resistance_percent,'raw_damage',p_raw_damage,'resisted_damage',v_resisted,'post_resistance_damage',v_remaining);
end;
$function$;
revoke all on function private.ir_calculate_elemental_resistance(jsonb,text,numeric) from public, anon, authenticated;
