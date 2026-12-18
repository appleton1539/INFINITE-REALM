create table if not exists public.instance_test_character_templates (
  id uuid primary key default gen_random_uuid(),
  scenario_entry_id uuid not null references public.entries(id) on delete cascade,
  template_key text not null,
  display_name text not null,
  role_title text not null,
  description text not null default '',
  test_focus text[] not null default '{}',
  character_data jsonb not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (scenario_entry_id, template_key),
  constraint instance_test_character_templates_key_check check (template_key ~ '^[a-z0-9_-]{2,48}$'),
  constraint instance_test_character_templates_data_object check (jsonb_typeof(character_data) = 'object')
);

alter table public.instance_test_character_templates enable row level security;
revoke all on public.instance_test_character_templates from anon, authenticated;
grant select on public.instance_test_character_templates to authenticated;
grant all on public.instance_test_character_templates to service_role;

create policy "authenticated users read active test character templates"
on public.instance_test_character_templates
for select to authenticated
using (is_active = true);

create policy "admins manage test character templates"
on public.instance_test_character_templates
for all to authenticated
using ((select private.ir_is_admin()))
with check ((select private.ir_is_admin()));

create index if not exists idx_instance_test_character_templates_scenario_active
on public.instance_test_character_templates(scenario_entry_id, is_active);

create or replace function private.ir_create_developer_test_character(
  p_instance_id uuid,
  p_template_key text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_template public.instance_test_character_templates%rowtype;
  v_character_id uuid;
  v_member_id uuid;
  v_user_role text;
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;

  select p.role::text into v_user_role
  from public.profiles p
  where p.id = v_user_id;

  if v_user_role is distinct from 'player' then
    raise exception 'Developer test character selection requires a normal player account';
  end if;

  select i.* into v_instance
  from public.instances i
  where i.id = p_instance_id
  for update;

  if not found then
    raise exception 'Test instance not found';
  end if;

  if v_instance.test_mode is not true
     or v_instance.visibility <> 'private'
     or v_instance.max_players <> 1
     or v_instance.status <> 'recruiting' then
    raise exception 'This instance is not open for single-player developer testing';
  end if;

  if v_instance.gm_id = v_user_id then
    raise exception 'The instance GM cannot join as its player';
  end if;

  if v_instance.scenario_entry_id is null then
    raise exception 'Test instance has no bound scenario';
  end if;

  select t.* into v_template
  from public.instance_test_character_templates t
  where t.scenario_entry_id = v_instance.scenario_entry_id
    and t.template_key = p_template_key
    and t.is_active = true;

  if not found then
    raise exception 'Selected test character template is unavailable for this scenario';
  end if;

  if exists (select 1 from public.characters c where c.owner_id = v_user_id) then
    raise exception 'This account already owns a character; the current account limit is one character';
  end if;

  if exists (
    select 1 from public.instance_members m
    where m.instance_id = p_instance_id
      and m.user_id = v_user_id
  ) then
    raise exception 'This account already has a membership record for this instance';
  end if;

  if exists (
    select 1 from public.instance_members m
    where m.instance_id = p_instance_id
      and m.member_role = 'player'
      and m.status in ('pending','approved')
  ) then
    raise exception 'The single player seat has already been requested or assigned';
  end if;

  insert into public.characters(
    owner_id, source_entry_id, status, character_data, portrait_path, is_npc
  )
  values (
    v_user_id,
    v_instance.scenario_entry_id,
    'active'::public.ir_character_status,
    v_template.character_data,
    null,
    false
  )
  returning id into v_character_id;

  insert into public.instance_members(
    instance_id, user_id, character_id, member_role, status, reviewed_at, reviewed_by
  )
  values (
    p_instance_id, v_user_id, v_character_id, 'player', 'approved', now(), v_instance.gm_id
  )
  returning id into v_member_id;

  return jsonb_build_object(
    'instance_id', p_instance_id,
    'membership_id', v_member_id,
    'character_id', v_character_id,
    'template_key', v_template.template_key,
    'character_name', v_template.display_name,
    'status', 'approved',
    'test_mode', true,
    'reward_policy', 'none'
  );
end;
$function$;

revoke all on function private.ir_create_developer_test_character(uuid,text) from public, anon;
grant execute on function private.ir_create_developer_test_character(uuid,text) to authenticated;

create or replace function public.create_developer_test_character(
  p_instance_id uuid,
  p_template_key text
)
returns jsonb
language sql
security invoker
set search_path = ''
as $function$
  select private.ir_create_developer_test_character(p_instance_id, p_template_key);
$function$;

revoke all on function public.create_developer_test_character(uuid,text) from public, anon;
grant execute on function public.create_developer_test_character(uuid,text) to authenticated;

insert into public.instance_test_character_templates(
  scenario_entry_id, template_key, display_name, role_title, description, test_focus, character_data
)
values
(
  '35ada177-b456-424d-91db-6e5ed2ecbe3a',
  'shen-yao',
  '沈曜',
  '前線守衛',
  '受過基礎安保訓練，擅長近距離應對、承受壓力與保護撤離路線。',
  array['近戰與基本攻擊流程','承受傷害與生命值更新','掩護及環境互動'],
  jsonb_build_object(
    'cname','沈曜','ctitle','前線守衛','crace','人類','cclass','安保人員','cage','24','gender','男性','corigin','殖民地安保部門',
    'cappearance','短黑髮，體格結實，左眉有一道舊傷。','cbackground','曾任殖民地設施安保人員，熟悉基本巡查、門禁與撤離程序。此次以臨時調查員身分進入觀測站。',
    'cskills','基本近戰與防護訓練（測試敘事資料，尚未綁定正式戰技）',
    'known_skills',jsonb_build_array('基本近戰訓練（待正式戰技資料核准）','基本掩護與撤離程序（敘事測試）'),
    'spells','', 'passives',jsonb_build_array(), 'cgear','測試裝備需求：近戰武器、輕型護甲、照明棒、醫療包。此欄僅為測試配置說明，未建立正式背包物品。',
    'attributes',jsonb_build_object('STR',15,'DEX',13,'CON',14,'INT',9,'WIS',10,'CHA',8,'WIL',10,'LUK',8),
    'pointCost',27,'ruleNote','開發者測試角色範本；屬性依角色創建 V1.4 的 27 點購點表。技能與裝備文字不是已授予的正式規則資料。',
    'derived_stats',jsonb_build_object('max_hp',90,'current_hp',90,'max_mp',55,'current_mp',55,'HP',jsonb_build_object('value',90,'formula','20 + CON × 5'),'MP',jsonb_build_object('value',55,'formula','10 + INT × 5'),'dead',false,'incapacitated',false,'death_threshold',-14)
  )
),
(
  '35ada177-b456-424d-91db-6e5ed2ecbe3a',
  'hsu-zhixia',
  '許知夏',
  '技術偵察員',
  '擅長觀察、終端分析與尋找替代路徑，適合測試非戰鬥解法。',
  array['搜索與線索解鎖','終端分析與門禁互動','替代路徑與資訊取得'],
  jsonb_build_object(
    'cname','許知夏','ctitle','技術偵察員','crace','人類','cclass','技術偵察員','cage','22','gender','女性','corigin','深空測繪隊',
    'cappearance','深棕色短髮，攜帶折疊式資料終端，目光敏銳。','cbackground','曾任深空測繪隊的技術偵察員，負責掃描環境、分析設備與記錄異常。面對未知威脅時傾向先蒐集資訊。',
    'cskills','基礎電子設備操作（測試敘事資料，尚未綁定正式技能）',
    'known_skills',jsonb_build_array('基礎設備檢查（敘事測試）','現場線索整理（敘事測試）'),
    'spells','', 'passives',jsonb_build_array(), 'cgear','測試裝備需求：遠距武器、維修工具、掃描器、急救包。未建立正式背包物品或武器攻擊規格。',
    'attributes',jsonb_build_object('STR',8,'DEX',15,'CON',11,'INT',14,'WIS',13,'CHA',9,'WIL',10,'LUK',8),
    'pointCost',27,'ruleNote','開發者測試角色範本；屬性依角色創建 V1.4 的 27 點購點表。技能與裝備文字不是已授予的正式規則資料。',
    'derived_stats',jsonb_build_object('max_hp',75,'current_hp',75,'max_mp',80,'current_mp',80,'HP',jsonb_build_object('value',75,'formula','20 + CON × 5'),'MP',jsonb_build_object('value',80,'formula','10 + INT × 5'),'dead',false,'incapacitated',false,'death_threshold',-11)
  )
),
(
  '35ada177-b456-424d-91db-6e5ed2ecbe3a',
  'ku-mingze',
  '顧明澤',
  '工程支援員',
  '擅長設備維修、電力系統與機械結構判讀，適合測試環境互動。',
  array['修復供電與設備互動','拆解障礙與機械判定','戰鬥環境物件互動'],
  jsonb_build_object(
    'cname','顧明澤','ctitle','工程支援員','crace','人類','cclass','設備工程師','cage','26','gender','男性','corigin','空間站維護部門',
    'cappearance','戴著護目鏡，袖口沾有機油，隨身攜帶工具腰包。','cbackground','長期負責空間站設備維護，熟悉電力、管線與機械結構。習慣先確認設備狀態，再決定是否動手。',
    'cskills','基礎機械維護（測試敘事資料，尚未綁定正式技能）',
    'known_skills',jsonb_build_array('基礎機械檢查（敘事測試）','設備維護流程（敘事測試）'),
    'spells','', 'passives',jsonb_build_array(), 'cgear','測試裝備需求：維修工具組、絕緣手套、攜帶式電源、照明棒。未建立正式背包物品。',
    'attributes',jsonb_build_object('STR',8,'DEX',13,'CON',10,'INT',15,'WIS',14,'CHA',9,'WIL',10,'LUK',9),
    'pointCost',27,'ruleNote','開發者測試角色範本；屬性依角色創建 V1.4 的 27 點購點表。技能與裝備文字不是已授予的正式規則資料。',
    'derived_stats',jsonb_build_object('max_hp',70,'current_hp',70,'max_mp',85,'current_mp',85,'HP',jsonb_build_object('value',70,'formula','20 + CON × 5'),'MP',jsonb_build_object('value',85,'formula','10 + INT × 5'),'dead',false,'incapacitated',false,'death_threshold',-10)
  )
),
(
  '35ada177-b456-424d-91db-6e5ed2ecbe3a',
  'ye-qinghe',
  '葉青禾',
  '醫療支援員',
  '擅長生命徵象判讀、急救與穩定傷患，適合測試醫療紀錄及救援流程。',
  array['醫療區探索與紀錄分析','傷勢辨識與救援互動','HP／狀態系統測試'],
  jsonb_build_object(
    'cname','葉青禾','ctitle','醫療支援員','crace','人類','cclass','醫療技術員','cage','23','gender','女性','corigin','殖民地醫療中心',
    'cappearance','黑色長髮束成低馬尾，制服口袋整齊放著醫療記錄板。','cbackground','曾在殖民地醫療中心負責急救與病患轉送，能辨識常見生命徵象異常，但不具備超自然治療能力。',
    'cskills','基礎急救與生命徵象判讀（測試敘事資料，尚未綁定正式技能）',
    'known_skills',jsonb_build_array('基礎急救知識（敘事測試）','生命徵象判讀（敘事測試）'),
    'spells','', 'passives',jsonb_build_array(), 'cgear','測試裝備需求：急救包、診斷儀、醫療記錄板、照明棒。未建立正式背包物品或治療效果規格。',
    'attributes',jsonb_build_object('STR',8,'DEX',8,'CON',13,'INT',14,'WIS',15,'CHA',12,'WIL',10,'LUK',8),
    'pointCost',27,'ruleNote','開發者測試角色範本；屬性依角色創建 V1.4 的 27 點購點表。技能與裝備文字不是已授予的正式規則資料。',
    'derived_stats',jsonb_build_object('max_hp',85,'current_hp',85,'max_mp',80,'current_mp',80,'HP',jsonb_build_object('value',85,'formula','20 + CON × 5'),'MP',jsonb_build_object('value',80,'formula','10 + INT × 5'),'dead',false,'incapacitated',false,'death_threshold',-13)
  )
)
on conflict (scenario_entry_id, template_key) do update set
  display_name=excluded.display_name,
  role_title=excluded.role_title,
  description=excluded.description,
  test_focus=excluded.test_focus,
  character_data=excluded.character_data,
  is_active=true,
  updated_at=now();

create or replace function public.create_developer_test_character(
  p_instance_id uuid,
  p_template_key text
)
returns jsonb
language sql
security invoker
set search_path = ''
as $function$
  select private.ir_create_developer_test_character(p_instance_id, p_template_key);
$function$;
