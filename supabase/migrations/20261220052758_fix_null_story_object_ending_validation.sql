create or replace function public.finish_developer_test_instance(
  p_instance_id uuid,
  p_gm_user_id uuid,
  p_outcome text,
  p_summary text default ''::text
)
returns jsonb
language plpgsql
set search_path to ''
as $function$
declare
  v_instance public.instances%rowtype;
  v_runtime public.instance_story_runtime%rowtype;
  v_result_id uuid;
  v_record_status text;
  v_lin_che_status text;
  v_summary text := btrim(coalesce(p_summary,''));
begin
  if p_instance_id is null or p_gm_user_id is null
     or p_outcome not in ('success','partial_success','failure','abandoned')
     or char_length(v_summary) < 20 or char_length(v_summary) > 4000 then
    raise exception '測試副本結束資料不正確；結局紀錄須為 20 至 4000 字元。' using errcode = '22023';
  end if;

  select * into v_instance
  from public.instances i
  where i.id=p_instance_id and i.gm_id=p_gm_user_id
    and i.status='active' and i.test_mode=true
  for update;

  if not found then
    raise exception '只有進行中的開發者測試副本 GM 可以結束副本。'
      using errcode = '42501';
  end if;

  select * into v_runtime
  from public.instance_story_runtime r
  where r.instance_id=p_instance_id and r.status='active'
  for update;

  if not found then
    raise exception '測試劇情狀態尚未初始化，不能結束副本。' using errcode = '22023';
  end if;

  v_record_status := v_runtime.story_state #>> '{objects,star_core_record_case,status}';
  v_lin_che_status := v_runtime.story_state #>> '{npcs,lin_che,status}';

  if p_outcome in ('success','partial_success') and v_runtime.current_scene_key <> 'S5' then
    raise exception '成功或部分成功必須先抵達撤離對接口（S5），並在結局紀錄中說明實際撤離結果。' using errcode = '22023';
  end if;

  if p_outcome='success' and v_record_status is distinct from 'delivered' then
    raise exception '成功結局必須有已核准的星核記錄匣交付紀錄；僅取得或持有不算完成撤離交付。' using errcode = '22023';
  end if;

  if p_outcome='partial_success'
     and v_record_status='delivered'
     and v_lin_che_status='rescued' then
    raise exception '星核記錄匣已交付且林澈已救出，不能判定為部分成功；請依實際其他失敗條件判定。' using errcode = '22023';
  end if;

  insert into public.developer_test_results(
    instance_id,finished_by,outcome,summary,reward_awarded,reward_payload
  ) values (
    p_instance_id,p_gm_user_id,p_outcome,v_summary,false,
    '{"total":0,"world_echoes":0,"world_hearts":0,"items":[],"experience":0}'::jsonb
  ) returning id into v_result_id;

  update public.instance_story_runtime
  set status='completed',revision=revision+1,updated_at=now(),updated_by=p_gm_user_id
  where instance_id=p_instance_id;

  update public.instances
  set status='completed',ended_at=now(),updated_at=now()
  where id=p_instance_id;

  return jsonb_build_object(
    'result_id',v_result_id,'instance_id',p_instance_id,
    'outcome',p_outcome,'reward_awarded',false,
    'reward_payload','{"total":0,"world_echoes":0,"world_hearts":0,"items":[],"experience":0}'::jsonb
  );
end;
$function$;
