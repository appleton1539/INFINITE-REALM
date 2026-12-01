-- Harden the legacy GM manual status creator.
-- Retain the RPC contract, but ignore client-supplied initial_roll and use server CSPRNG.

create or replace function private.create_character_effect(
  p_cast_log_id uuid,
  p_target_character_id uuid,
  p_effect_name text,
  p_effect_type text,
  p_amount numeric,
  p_duration_rounds integer,
  p_metadata jsonb default '{}'::jsonb
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_role text;
  v_log public.spell_cast_logs%rowtype;
  v_id uuid;
  v_meta jsonb := coalesce(p_metadata,'{}'::jsonb);
  v_data jsonb;
  v_attrs jsonb;
  v_attr numeric;
  v_mod integer;
  v_dc integer;
  v_roll integer;
  v_skill integer;
  v_bonus integer;
  v_total integer;
  v_resisted boolean := false;
  v_action text;
  v_blocked jsonb;
begin
  if v_user is null then raise exception '請先登入。'; end if;
  select role::text into v_role from public.profiles where id=v_user;
  if coalesce(v_role,'') not in ('gm','admin','super_admin') then
    raise exception '只有 GM 或管理員可以建立角色狀態。';
  end if;
  if p_effect_type not in ('shield','dot','hot','control','buff','debuff','summon','utility') then
    raise exception '不支援的狀態類型。';
  end if;
  if p_effect_name is null or length(btrim(p_effect_name))=0 or length(p_effect_name)>120 then
    raise exception '請輸入 1 至 120 字的狀態名稱。';
  end if;
  if p_amount is null or p_amount<0 or p_duration_rounds is null or p_duration_rounds<1 or p_duration_rounds>1000 then
    raise exception '數值或持續回合不合法。';
  end if;
  if jsonb_typeof(v_meta) is distinct from 'object' then
    raise exception '狀態 metadata 必須是 JSON 物件。';
  end if;
  if p_effect_type in ('shield','dot','hot') and p_amount<=0 then
    raise exception '護盾、持續傷害與持續治療的數值必須大於 0。';
  end if;

  select * into v_log from public.spell_cast_logs
  where id=p_cast_log_id for update;
  if not found or v_log.resolution_status<>'success' then
    raise exception '只能從已判定成功的施法建立狀態。';
  end if;

  select character_data into v_data from public.characters
  where id=p_target_character_id for update;
  if not found then raise exception '找不到目標角色。'; end if;

  if p_effect_type='control' then
    if p_duration_rounds>100 then raise exception '控制效果持續時間不得超過 100 回合。'; end if;
    if v_meta->>'resistance_attribute' not in ('STR','DEX','CON','INT','WIS','CHA','LUK','WIL') then
      raise exception '控制效果必須指定有效的抵抗屬性。';
    end if;
    if coalesce(v_meta->>'resistance_dc','') !~ '^[0-9]+$' then
      raise exception '控制效果必須提供有效 DC。';
    end if;
    v_dc := (v_meta->>'resistance_dc')::integer;
    if v_dc<1 or v_dc>100 then raise exception 'DC 必須介於 1 至 100。'; end if;

    v_blocked := v_meta->'blocked_actions';
    if jsonb_typeof(v_blocked) is distinct from 'array' or jsonb_array_length(v_blocked)=0 then
      raise exception '控制效果必須指定至少一種封鎖行動。';
    end if;
    for v_action in select jsonb_array_elements_text(v_blocked)
    loop
      if v_action not in ('all','movement','attack','spellcasting','reactions') then
        raise exception '不支援的控制行動類別：%',v_action;
      end if;
    end loop;
    if v_blocked ? 'all' then v_blocked := '["all"]'::jsonb; end if;

    if coalesce(v_meta->>'resistance_skill_bonus','0') !~ '^-?[0-9]+$'
       or coalesce(v_meta->>'resistance_modifier','0') !~ '^-?[0-9]+$' then
      raise exception '抵抗熟練與情境修正必須是整數。';
    end if;
    v_skill := coalesce((v_meta->>'resistance_skill_bonus')::integer,0);
    v_bonus := coalesce((v_meta->>'resistance_modifier')::integer,0);

    v_attrs := v_data->'attributes';
    if jsonb_typeof(v_attrs->(v_meta->>'resistance_attribute'))='object' then
      v_attr := (v_attrs->(v_meta->>'resistance_attribute')->>'value')::numeric;
    else
      v_attr := (v_attrs->>(v_meta->>'resistance_attribute'))::numeric;
    end if;
    if v_attr is null then raise exception '目標角色缺少指定抵抗屬性。'; end if;

    v_roll := private.ir_secure_d20();
    v_mod := floor((v_attr-10)/2)::integer;
    v_total := v_roll+v_mod+v_skill+v_bonus;
    v_resisted := v_total>=v_dc;
    v_meta := (v_meta-'initial_roll') || jsonb_build_object(
      'blocked_actions',v_blocked,
      'initial_check',jsonb_build_object(
        'd20',v_roll,'attribute_value',v_attr,'attribute_modifier',v_mod,
        'skill_bonus',v_skill,'situational_modifier',v_bonus,
        'total',v_total,'dc',v_dc,'success',v_resisted
      ),
      'resistance_history',jsonb_build_array(
        jsonb_build_object('round',0,'d20',v_roll,'total',v_total,'dc',v_dc,'success',v_resisted)
      ),
      'resistance_server_authoritative',true
    );
  end if;

  insert into public.character_effects(
    character_id,source_cast_log_id,source_spell_id,effect_name,effect_type,
    amount,remaining_rounds,metadata,status,created_by
  ) values (
    p_target_character_id,p_cast_log_id,v_log.spell_id,btrim(p_effect_name),
    p_effect_type,p_amount,p_duration_rounds,v_meta,
    case when v_resisted then 'expired' else 'active' end,v_user
  ) returning id into v_id;

  return jsonb_build_object(
    'success',true,'effect_id',v_id,'initial_resisted',v_resisted,
    'initial_check',v_meta->'initial_check'
  );
end;
$$;
