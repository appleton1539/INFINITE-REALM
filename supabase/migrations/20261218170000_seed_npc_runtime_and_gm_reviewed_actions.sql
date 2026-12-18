-- Seed private NPC runtime defaults and enforce GM-reviewed, one-hop NPC actions.
update public.scenario_gm_secrets s
set gm_context = s.gm_context || jsonb_build_object(
  'npc_runtime_defaults', jsonb_build_object(
    'lin_che', jsonb_build_object('status','trapped','relationship','wary','location','S2','memory','[]'::jsonb,'last_action',null),
    'qiongdeng', jsonb_build_object('status','present','relationship','neutral','location','offscreen','memory','[]'::jsonb,'last_action',null),
    'luo_wenyue', jsonb_build_object('status','unknown','relationship','unavailable','location','unknown','memory','[]'::jsonb,'last_action',null),
    'zhou_yining', jsonb_build_object('status','unknown','relationship','unavailable','location','unknown','memory','[]'::jsonb,'last_action',null),
    'chen_yuchuan', jsonb_build_object('status','unknown','relationship','unavailable','location','unknown','memory','[]'::jsonb,'last_action',null)
  ),
  'npc_movement_rules', jsonb_build_object(
    'scene_adjacency', jsonb_build_object(
      'S0', jsonb_build_array('S1'),
      'S1', jsonb_build_array('S0','S2'),
      'S2', jsonb_build_array('S1','S3'),
      'S3', jsonb_build_array('S2','S4'),
      'S4', jsonb_build_array('S3','S5'),
      'S5', jsonb_build_array('S4')
    ),
    'max_scene_steps_per_action', 1,
    'movement_requires_action', 'move',
    'trapped_npc_must_be_rescued_before_moving', true,
    'scene_transition_does_not_automatically_move_npcs', true
  ),
  'npc_action_rules', jsonb_build_object(
    'actions_by_npc', jsonb_build_object(
      'lin_che', jsonb_build_array('wait','move','investigate','assist','speak','interact','withdraw'),
      'qiongdeng', jsonb_build_array('wait','investigate','speak','interact'),
      'luo_wenyue', jsonb_build_array(),
      'zhou_yining', jsonb_build_array(),
      'chen_yuchuan', jsonb_build_array()
    ),
    'gm_review_required', true,
    'max_actions_per_npc_per_proposal', 1,
    'action_note_required', true
  )
)
from public.entry_versions ev
join public.entries e on e.id=ev.entry_id
where s.version_id=ev.id
  and e.slug='ash-under-observatory-07'
  and ev.version_label='v0.7-dev'
  and ev.status='draft';

do $migration$
declare
  v_oid oid;
  v_name text;
  v_def text;
  v_old text;
  v_new text;
  v_action_validation text := $action_validation$
    v_current_location := coalesce(
      v_runtime.story_state->'npcs'->v_key->>'location',
      v_secret.gm_context->'npc_runtime_defaults'->v_key->>'location',
      'unknown'
    );
    v_current_status := coalesce(
      v_runtime.story_state->'npcs'->v_key->>'status',
      v_secret.gm_context->'npc_runtime_defaults'->v_key->>'status',
      'unknown'
    );
    if v_value ? 'action' then
      v_action := v_value->>'action';
      if jsonb_typeof(v_value->'action') <> 'string'
         or v_action not in ('wait','move','investigate','assist','speak','interact','withdraw')
         or not coalesce((v_secret.gm_context->'npc_action_rules'->'actions_by_npc'->v_key) ? v_action,false) then
        raise exception 'NPC 行動類型不在此角色允許清單。' using errcode='22023';
      end if;
      if not (v_value ? 'action_note')
         or jsonb_typeof(v_value->'action_note') <> 'string'
         or length(btrim(v_value->>'action_note')) not between 1 and 300 then
        raise exception 'NPC 行動必須附上 1 至 300 字的理由／行動摘要。' using errcode='22023';
      end if;
      if v_action='move' then
        v_destination := v_value->>'location';
        if v_current_status='trapped'
           or not (v_value ? 'location')
           or v_current_location not in ('S0','S1','S2','S3','S4','S5')
           or not coalesce((v_secret.gm_context->'npc_movement_rules'->'scene_adjacency'->v_current_location) ? v_destination,false) then
          raise exception 'NPC 只能移動到目前場景相鄰的一個場景；受困角色必須先完成救援。' using errcode='22023';
        end if;
      elsif v_value ? 'location' and v_value->>'location' <> v_current_location then
        raise exception '非移動行動不得改變 NPC 所在場景。' using errcode='22023';
      end if;
    elsif v_value ? 'action_note' then
      raise exception 'NPC action_note 必須搭配 action。' using errcode='22023';
    elsif v_value ? 'location' and v_value->>'location' <> v_current_location then
      raise exception 'NPC 位置變更必須提出 move 行動並通過相鄰場景檢查。' using errcode='22023';
    end if;
$action_validation$;
begin
  -- Start runtime with the private NPC defaults; this is still non-destructive on repeat calls.
  select p.oid into v_oid
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='public' and p.proname='start_ai_story_runtime';
  if v_oid is null then raise exception 'start_ai_story_runtime not found'; end if;
  v_def := pg_get_functiondef(v_oid);
  v_old := $old$values(p_instance_id,v_version.id,'S0','{"scene_flags":{},"clues":{},"objectives":{},"npcs":{}}'::jsonb,$old$;
  v_new := $new$values(p_instance_id,v_version.id,'S0',
    jsonb_build_object('scene_flags','{}'::jsonb,'clues','{}'::jsonb,'objectives','{}'::jsonb,
      'npcs',coalesce(v_scenario_gm_context->'npc_runtime_defaults','{}'::jsonb)),
    $new$;
  if position(v_old in v_def)=0 then raise exception 'Could not locate story runtime initial state seed'; end if;
  execute replace(v_def,v_old,v_new);

  foreach v_name in array array['create_ai_story_proposal','review_ai_story_proposal']
  loop
    select p.oid into v_oid
    from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname=v_name;
    if v_oid is null then raise exception 'Required proposal function % not found',v_name; end if;
    v_def := pg_get_functiondef(v_oid);

    v_old := $old$k not in ('status','relationship','location','memory_note')$old$;
    v_new := $new$k not in ('status','relationship','location','memory_note','action','action_note')$new$;
    if position(v_old in v_def)=0 then raise exception 'NPC field allowlist anchor missing in %',v_name; end if;
    v_def := replace(v_def,v_old,v_new);

    v_old := $old$  v_scene text;
  v_key text;
  v_value jsonb;$old$;
    v_new := $new$  v_scene text;
  v_key text;
  v_value jsonb;
  v_current_location text;
  v_current_status text;
  v_action text;
  v_destination text;$new$;
    if position(v_old in v_def)>0 then
      v_def := replace(v_def,v_old,v_new);
    elsif v_name='create_ai_story_proposal' then
      v_old := $old$  v_field text;
  v_authorized boolean;$old$;
      v_new := $new$  v_field text;
  v_current_location text;
  v_current_status text;
  v_action text;
  v_destination text;
  v_authorized boolean;$new$;
      if position(v_old in v_def)=0 then raise exception 'Create proposal declaration anchor missing'; end if;
      v_def := replace(v_def,v_old,v_new);
    end if;

    v_old := $old$    if v_value ? 'memory_note' and (
       jsonb_typeof(v_value->'memory_note')<>'string'
       or length(btrim(v_value->>'memory_note')) not between 1 and 300
    ) then raise exception 'NPC 記憶摘要長度必須為 1 至 300 字。' using errcode='22023'; end if;$old$;
    if position(v_old in v_def)=0 then raise exception 'NPC memory validation anchor missing in %',v_name; end if;
    v_def := replace(v_def,v_old,v_old || E'\n' || v_action_validation);

    if v_name='review_ai_story_proposal' then
      v_old := $old$    if v_value ? 'location' then v_npc_state:=jsonb_set(v_npc_state,'{location}',v_value->'location',true); end if;$old$;
      v_new := $new$    if v_value ? 'location' then v_npc_state:=jsonb_set(v_npc_state,'{location}',v_value->'location',true); end if;
    if v_value ? 'action' then
      v_npc_state:=jsonb_set(v_npc_state,'{last_action}',
        jsonb_build_object('type',v_value->'action','note',v_value->'action_note',
          'approved_revision',v_runtime.revision+1,'approved_at',now()),true);
    end if;$new$;
      if position(v_old in v_def)=0 then raise exception 'NPC location apply anchor missing'; end if;
      v_def := replace(v_def,v_old,v_new);
    end if;
    execute v_def;
  end loop;
end;
$migration$;
