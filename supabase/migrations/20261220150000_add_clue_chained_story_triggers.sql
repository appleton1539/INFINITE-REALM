-- Chain authored script events after an evidence flag is approved in story runtime.
create or replace function private.evaluate_instance_event_triggers(
  p_instance_id uuid,p_trigger_type text,p_context jsonb
) returns integer language plpgsql security definer set search_path='' as $function$
declare
  v_map jsonb; v_trigger jsonb; v_when jsonb; v_then jsonb; v_trigger_id text;
  v_event_id bigint; v_fired integer:=0; v_region text; v_x integer; v_y integer;
  v_elapsed bigint; v_npc text; v_message text; v_clue text; v_match boolean;
begin
  if p_trigger_type not in ('location','npc_dialogue','elapsed_time','clue_acquired') then return 0; end if;
  select s.region_map into v_map from private.instance_world_states s where s.instance_id=p_instance_id;
  if not found or jsonb_typeof(v_map->'event_triggers')<>'array' then return 0; end if;
  v_region:=p_context->>'region_key';
  v_x:=case when coalesce(p_context->>'x','') ~ '^-?[0-9]+$' then (p_context->>'x')::integer end;
  v_y:=case when coalesce(p_context->>'y','') ~ '^-?[0-9]+$' then (p_context->>'y')::integer end;
  v_elapsed:=case when coalesce(p_context->>'elapsed_game_seconds','') ~ '^[0-9]+$' then (p_context->>'elapsed_game_seconds')::bigint end;
  v_npc:=p_context->>'npc_name'; v_message:=coalesce(p_context->>'message',''); v_clue:=p_context->>'clue_key';
  for v_trigger in select t.item from jsonb_array_elements(v_map->'event_triggers') as t(item)
    where jsonb_typeof(t.item)='object' and coalesce(t.item->>'enabled','true')<>'false'
      and coalesce(t.item->>'repeat','once')='once'
  loop
    v_when:=v_trigger->'when'; v_then:=v_trigger->'then'; v_trigger_id:=nullif(v_trigger->>'id','');
    if v_trigger_id is null or jsonb_typeof(v_when)<>'object' or jsonb_typeof(v_then)<>'object'
       or v_when->>'type'<>p_trigger_type then continue; end if;
    v_match:=false;
    if p_trigger_type='location' then
      v_match:=v_region is not null and v_region=v_when->>'region_key' and v_x is not null and v_y is not null
        and v_x=case when coalesce(v_when->>'x','') ~ '^[0-9]+$' then (v_when->>'x')::integer else -999999 end
        and v_y=case when coalesce(v_when->>'y','') ~ '^[0-9]+$' then (v_when->>'y')::integer else -999999 end;
    elsif p_trigger_type='npc_dialogue' then
      v_match:=v_npc is not null and lower(v_npc)=lower(coalesce(v_when->>'npc_name',''))
        and (nullif(v_when->>'contains_text','') is null or position(lower(v_when->>'contains_text') in lower(v_message))>0);
    elsif p_trigger_type='elapsed_time' then
      v_match:=v_elapsed is not null and coalesce(v_when->>'elapsed_seconds','') ~ '^[0-9]+$'
        and coalesce((p_context->>'previous_elapsed_game_seconds')::bigint,0)<(v_when->>'elapsed_seconds')::bigint
        and v_elapsed >= (v_when->>'elapsed_seconds')::bigint;
    elsif p_trigger_type='clue_acquired' then
      v_match:=v_clue is not null and v_clue=v_when->>'clue_key';
    end if;
    if not v_match then continue; end if;
    insert into public.instance_story_events(instance_id,actor_kind,event_type,visibility,payload)
    values(p_instance_id,'system','script_trigger','public',jsonb_build_object(
      'trigger_id',v_trigger_id,'trigger_name',left(coalesce(v_trigger->>'name','劇本事件'),100),
      'trigger_type',p_trigger_type,'title',left(coalesce(v_then->>'title','劇情事件'),120),
      'description',left(coalesce(v_then->>'description',''),2000),'context',coalesce(p_context,'{}'::jsonb)))
    returning id into v_event_id;
    insert into private.instance_event_trigger_firings(instance_id,trigger_id,event_id)
    values(p_instance_id,v_trigger_id,v_event_id) on conflict(instance_id,trigger_id) do nothing;
    if found then v_fired:=v_fired+1; else delete from public.instance_story_events where id=v_event_id; end if;
  end loop;
  return v_fired;
end;
$function$;

create or replace function private.on_instance_story_clue_trigger()
returns trigger language plpgsql security definer set search_path='' as $function$
declare v_key text; v_value jsonb;
begin
  if new.story_state->'clues' is not distinct from old.story_state->'clues' then return new; end if;
  for v_key,v_value in select key,value from jsonb_each(coalesce(new.story_state->'clues','{}'::jsonb)) loop
    if v_value='true'::jsonb and coalesce(old.story_state->'clues'->v_key,'false'::jsonb)<>'true'::jsonb then
      perform private.evaluate_instance_event_triggers(new.instance_id,'clue_acquired',
        jsonb_build_object('clue_key',v_key,'revision',new.revision,'source','gm_approved_story_proposal'));
    end if;
  end loop;
  return new;
end;
$function$;

revoke all on function private.evaluate_instance_event_triggers(uuid,text,jsonb) from public,anon,authenticated;
revoke all on function private.on_instance_story_clue_trigger() from public,anon,authenticated;
drop trigger if exists instance_story_clue_event_triggers on public.instance_story_runtime;
create trigger instance_story_clue_event_triggers after update of story_state on public.instance_story_runtime
for each row execute function private.on_instance_story_clue_trigger();
