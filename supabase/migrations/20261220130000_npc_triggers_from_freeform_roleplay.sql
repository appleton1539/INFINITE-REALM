-- Let freeform roleplay naturally activate NPC dialogue triggers without a target picker.
create or replace function private.on_instance_npc_dialogue_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_message text;
  v_trigger jsonb;
  v_when jsonb;
  v_npc text;
begin
  if new.event_type <> 'player_action' or new.actor_kind <> 'player' then
    return new;
  end if;

  v_message := coalesce(new.payload->>'message',new.payload->>'user_message','');
  if v_message = '' then return new; end if;

  -- NPC names come from the authored script trigger definitions.
  -- A player may address an NPC in ordinary prose, e.g.「我轉向值班醫師：
  -- 『第七號實驗究竟發生了什麼？』」; no special command syntax is required.
  for v_trigger in
    select item
    from private.instance_world_states s
    cross join lateral jsonb_array_elements(
      case when jsonb_typeof(s.region_map->'event_triggers')='array'
        then s.region_map->'event_triggers' else '[]'::jsonb end
    ) as t(item)
    where s.instance_id=new.instance_id
      and t.item->'when'->>'type'='npc_dialogue'
      and coalesce(t.item->>'enabled','true')<>'false'
  loop
    v_when := v_trigger->'when';
    v_npc := nullif(btrim(v_when->>'npc_name'),'');
    if v_npc is null or position(lower(v_npc) in lower(v_message))=0 then
      continue;
    end if;

    -- Require a conversational cue or quoted speech, avoiding mere NPC mentions.
    if position('說' in v_message)=0
       and position('問' in v_message)=0
       and position('喊' in v_message)=0
       and position('回答' in v_message)=0
       and position('：「' in v_message)=0
       and position('「' in v_message)=0
       and position('『' in v_message)=0
       and position('"' in v_message)=0 then
      continue;
    end if;

    perform private.evaluate_instance_event_triggers(
      new.instance_id,'npc_dialogue',
      jsonb_build_object('npc_name',v_npc,'message',v_message,'source_event_id',new.id)
    );
  end loop;
  return new;
end;
$function$;

revoke all on function private.on_instance_npc_dialogue_trigger() from public, anon, authenticated;
