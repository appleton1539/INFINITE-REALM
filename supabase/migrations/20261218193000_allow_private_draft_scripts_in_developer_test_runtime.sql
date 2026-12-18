do $$
declare
  v_def text;
begin
  v_def := pg_get_functiondef('public.start_ai_story_runtime(uuid,uuid,jsonb)'::regprocedure);
  if position('ev.status=''published''::public.ir_status' in v_def)=0 then
    raise exception 'start_ai_story_runtime status predicate was not found; aborting safe replacement';
  end if;
  v_def := replace(v_def,'ev.status=''published''::public.ir_status',
    'ev.status in (''draft''::public.ir_status,''review''::public.ir_status,''published''::public.ir_status)');
  v_def := replace(v_def,'副本尚未綁定已發布的劇本版本。','副本尚未綁定可供開發者測試的劇本版本。');
  execute v_def;

  v_def := pg_get_functiondef('public.get_ai_story_context(uuid,uuid)'::regprocedure);
  if position('ev.status = ''published''::public.ir_status' in v_def)=0 then
    raise exception 'get_ai_story_context status predicate was not found; aborting safe replacement';
  end if;
  v_def := replace(v_def,'ev.status = ''published''::public.ir_status',
    'ev.status in (''draft''::public.ir_status,''review''::public.ir_status,''published''::public.ir_status)');
  v_def := replace(v_def,'副本綁定劇本版本不存在或已不再發布。','副本綁定劇本版本不存在或狀態不允許測試。');
  execute v_def;
end $$;
