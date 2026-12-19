-- Preserve the owner-null design for temporary developer-test characters
-- while requiring an approved instance membership to authorize their checks.

create or replace function private.ir_resolve_instance_attribute_check(
  p_instance_id uuid,
  p_character_id uuid,
  p_attribute text,
  p_dc integer,
  p_skill_bonus integer default 0,
  p_situational_modifier integer default 0,
  p_roll_type text default 'player_check'
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_instance public.instances%rowtype;
  v_character public.characters%rowtype;
  v_member public.instance_members%rowtype;
  v_attr_value integer;
  v_attr_mod integer;
  v_total_modifier integer;
  v_expression text;
  v_roll jsonb;
  v_runtime jsonb;
  v_die integer;
  v_total integer;
  v_dice_id uuid;
  v_check_id uuid;
  v_is_gm boolean := false;
begin
  if v_uid is null then raise exception '請先登入才能進行屬性檢定。'; end if;
  if p_instance_id is null or p_character_id is null then raise exception '缺少副本或角色。'; end if;
  if p_attribute not in ('STR','DEX','CON','INT','WIS','CHA','WIL') then raise exception '不支援的檢定屬性。'; end if;
  if p_dc is null or p_dc < 1 or p_dc > 300 then raise exception 'DC 必須介於 1 至 300。'; end if;
  if coalesce(p_skill_bonus,0) <> 0 then raise exception '一般屬性檢定不使用技能熟練度加值；此參數必須為 0。'; end if;
  if coalesce(p_situational_modifier,0) not between -100 and 100 then raise exception '情境修正值必須介於 -100 至 100。'; end if;
  if p_roll_type not in ('player_check','gm_check') then raise exception '不支援的檢定類型。'; end if;

  select * into v_instance from public.instances where id=p_instance_id and status='active';
  if not found then raise exception '只有進行中的副本可以進行正式檢定。'; end if;
  v_is_gm := v_instance.gm_id=v_uid or private.ir_is_admin();

  select * into v_member from public.instance_members
  where instance_id=p_instance_id and character_id=p_character_id and status='approved'
  limit 1;
  if not found then raise exception '指定角色不是此副本已核准的參與角色。'; end if;

  if p_roll_type='gm_check' then
    if not v_is_gm then raise exception 'GM 正式檢定僅限該副本 GM 或管理員。'; end if;
  else
    if v_member.user_id<>v_uid then raise exception '玩家只能替自己在此副本登記的角色進行檢定。'; end if;
    if v_is_gm and v_member.user_id<>v_uid then raise exception 'GM 若要替其他角色執行檢定，請使用 GM 正式檢定。'; end if;
    if coalesce(p_skill_bonus,0)<>0 or coalesce(p_situational_modifier,0)<>0 then
      raise exception '玩家檢定不可自行指定技能或情境修正；請等待可信技能規格與場景修正系統。';
    end if;
  end if;

  select * into v_character from public.characters
  where id=p_character_id and status='active';
  if not found then raise exception '角色不存在或未處於有效狀態。'; end if;
  if v_character.owner_id is distinct from v_member.user_id
     and not (v_character.is_test_character=true and v_character.owner_id is null and v_instance.test_mode=true) then
    raise exception '角色所有權驗證失敗。';
  end if;

  v_attr_value := round(private.ir_get_effective_character_attribute(p_character_id,p_attribute))::integer;
  v_attr_mod := floor((v_attr_value-10)::numeric/2)::integer;
  v_total_modifier := v_attr_mod + coalesce(p_skill_bonus,0) + coalesce(p_situational_modifier,0);
  if v_total_modifier>=0 then v_expression:='1d20+'||v_total_modifier::text;
  else v_expression:='1d20-'||abs(v_total_modifier)::text; end if;

  v_roll:=private.ir_roll_instance_expression(
    p_instance_id,v_expression,p_character_id,
    case when p_roll_type='gm_check' then 'gm_check' else 'public' end
  );
  v_runtime:=v_roll->'runtime';
  v_die:=((v_runtime->'rolls'->0->'rolls'->>0)::integer);
  v_total:=(v_runtime->>'result')::integer;
  v_dice_id:=(v_roll->>'id')::uuid;

  insert into public.instance_check_rolls(
    instance_id,dice_roll_id,user_id,character_id,roll_type,attribute,
    attribute_value,attribute_modifier,skill_bonus,situational_modifier,
    dc,die_result,total,outcome
  ) values (
    p_instance_id,v_dice_id,v_uid,p_character_id,p_roll_type,p_attribute,
    v_attr_value,v_attr_mod,coalesce(p_skill_bonus,0),coalesce(p_situational_modifier,0),
    p_dc,v_die,v_total,case when v_total>=p_dc then 'success' else 'failure' end
  ) returning id into v_check_id;

  return jsonb_build_object(
    'id',v_check_id,'dice_roll_id',v_dice_id,'instance_id',p_instance_id,
    'character_id',p_character_id,'roll_type',p_roll_type,'attribute',p_attribute,
    'attribute_value',v_attr_value,'attribute_modifier',v_attr_mod,
    'skill_bonus',coalesce(p_skill_bonus,0),'situational_modifier',coalesce(p_situational_modifier,0),
    'dc',p_dc,'die_result',v_die,'total',v_total,
    'outcome',case when v_total>=p_dc then 'success' else 'failure' end,
    'runtime',v_runtime,'expression',v_expression,'created_at',now()
  );
end;
$function$;

create or replace function public.gm_create_instance_check_request(
  p_instance_id uuid,p_character_id uuid,p_attribute text,p_dc integer,p_reason text
)
returns jsonb language plpgsql security definer set search_path=''
as $function$
declare
  v_user uuid:=auth.uid(); v_request_id uuid; v_event_id bigint; v_character_name text;
begin
  if v_user is null then raise exception '請先登入。' using errcode='42501'; end if;
  if p_instance_id is null or p_character_id is null
     or p_attribute not in ('STR','DEX','CON','INT','WIS','CHA','WIL')
     or p_dc is null or p_dc not between 1 and 300
     or p_reason is null or length(btrim(p_reason)) not between 1 and 500 then
    raise exception '檢定要求格式不正確。' using errcode='22023';
  end if;
  if not exists(select 1 from public.instances i where i.id=p_instance_id and i.gm_id=v_user and i.status='active') then
    raise exception '只有此進行中副本的 GM 可以發出檢定要求。' using errcode='42501';
  end if;
  select coalesce(c.character_data->>'cname',c.character_data->>'name',c.character_data->>'character_name','未命名角色')
  into v_character_name
  from public.instance_members m
  join public.characters c on c.id=m.character_id
  join public.instances i on i.id=m.instance_id
  where m.instance_id=p_instance_id and m.character_id=p_character_id
    and m.member_role='player' and m.status='approved' and c.status='active'
    and (c.owner_id=m.user_id or (c.is_test_character=true and c.owner_id is null and i.test_mode=true));
  if not found then raise exception '指定角色不是此副本的有效核准玩家角色。' using errcode='22023'; end if;

  insert into public.instance_check_requests(instance_id,character_id,requested_by,attribute,dc,reason)
  values(p_instance_id,p_character_id,v_user,p_attribute,p_dc,btrim(p_reason))
  returning id into v_request_id;
  insert into public.instance_story_events(instance_id,actor_kind,actor_user_id,event_type,visibility,payload)
  values(p_instance_id,'gm',v_user,'check_requested','public',
    jsonb_build_object('message','GM 要求 '||v_character_name||' 進行 '||p_attribute||' 屬性檢定：'||btrim(p_reason),
      'check_request_id',v_request_id,'character_id',p_character_id,'attribute',p_attribute,'reason',btrim(p_reason)))
  returning id into v_event_id;
  return jsonb_build_object('request_id',v_request_id,'event_id',v_event_id,'status','pending');
end;
$function$;

create or replace function public.get_gm_instance_check_overview(p_instance_id uuid)
returns jsonb language plpgsql security definer set search_path=''
as $function$
declare v_user uuid:=auth.uid(); v_targets jsonb; v_requests jsonb;
begin
  if v_user is null then raise exception '請先登入。' using errcode='42501'; end if;
  if not exists(select 1 from public.instances i where i.id=p_instance_id and i.gm_id=v_user and i.status='active') then
    raise exception '只有此進行中副本的 GM 可以查看檢定清單。' using errcode='42501';
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('character_id',c.id,'user_id',m.user_id,
    'name',coalesce(c.character_data->>'cname',c.character_data->>'name',c.character_data->>'character_name','未命名角色'))
    order by coalesce(c.character_data->>'cname',c.character_data->>'name',c.character_data->>'character_name','未命名角色')),'[]'::jsonb)
  into v_targets
  from public.instance_members m join public.characters c on c.id=m.character_id
  join public.instances i on i.id=m.instance_id
  where m.instance_id=p_instance_id and m.member_role='player' and m.status='approved'
    and c.status='active' and (c.owner_id=m.user_id or (c.is_test_character=true and c.owner_id is null and i.test_mode=true));
  select coalesce(jsonb_agg(jsonb_build_object('id',q.id,'character_id',q.character_id,'attribute',q.attribute,'dc',q.dc,
    'reason',q.reason,'status',q.status,'created_at',q.created_at,'total',r.total,'outcome',r.outcome,'die_result',r.die_result)
    order by q.created_at desc),'[]'::jsonb)
  into v_requests
  from (select * from public.instance_check_requests where instance_id=p_instance_id order by created_at desc limit 30) q
  left join public.instance_check_rolls r on r.id=q.check_roll_id;
  return jsonb_build_object('targets',v_targets,'requests',v_requests);
end;
$function$;

create or replace function public.get_my_instance_check_requests(p_instance_id uuid)
returns jsonb language plpgsql security definer set search_path=''
as $function$
declare v_user uuid:=auth.uid(); v_requests jsonb;
begin
  if v_user is null then raise exception '請先登入。' using errcode='42501'; end if;
  if not exists(select 1 from public.instances i join public.instance_members m on m.instance_id=i.id
    where i.id=p_instance_id and i.status='active' and m.user_id=v_user
      and m.member_role='player' and m.status='approved') then
    raise exception '你不是此副本的核准玩家。' using errcode='42501';
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('id',q.id,'attribute',q.attribute,'reason',q.reason,'status',q.status,
    'created_at',q.created_at,'dc',case when q.status='rolled' then q.dc else null end,
    'total',r.total,'outcome',r.outcome,'die_result',r.die_result) order by q.created_at desc),'[]'::jsonb)
  into v_requests
  from (select cr.* from public.instance_check_requests cr
    join public.instance_members m on m.instance_id=cr.instance_id and m.character_id=cr.character_id
    where cr.instance_id=p_instance_id and m.user_id=v_user and m.member_role='player' and m.status='approved'
    order by cr.created_at desc limit 20) q
  left join public.instance_check_rolls r on r.id=q.check_roll_id;
  return jsonb_build_object('requests',v_requests);
end;
$function$;
