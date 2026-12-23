-- psql only. Run exclusively against a disposable local database named ir_audit_test
-- after applying the reviewed draft and seeding synthetic fixtures.
-- Required psql variables: player_a, player_b, gm, character_a, character_b,
-- normal_instance, member_b, join_instance, flow_instance, other_test_character.
-- normal_instance must be recruiting with member_b pending for player_b.
-- join_instance must be recruiting/public and have no membership for player_a.
-- flow_instance must be recruiting/public, distinct from the test character's scope,
-- and have no membership for player_a. All IDs must be synthetic.
\set ON_ERROR_STOP on
begin;
do $$
begin
  if current_database() <> 'ir_audit_test'
     or (inet_server_addr() is not null and not (inet_server_addr() <<= inet '127.0.0.0/8'
         or inet_server_addr() = inet '::1')) then
    raise exception 'Disposable loopback database ir_audit_test required';
  end if;
end $$;
select set_config('night_shift.player_a', :'player_a', true),
       set_config('night_shift.player_b', :'player_b', true),
       set_config('night_shift.gm', :'gm', true),
       set_config('night_shift.character_a', :'character_a', true),
       set_config('night_shift.character_b', :'character_b', true),
       set_config('night_shift.normal_instance', :'normal_instance', true),
       set_config('night_shift.member_b', :'member_b', true),
       set_config('night_shift.join_instance', :'join_instance', true),
       set_config('night_shift.flow_instance', :'flow_instance', true),
       set_config('night_shift.other_test_character', :'other_test_character', true);
-- Verify fixtures before changing role so missing rows cannot produce false passes.
do $$
begin
  if not exists (select 1 from public.characters where id = current_setting('night_shift.character_a')::uuid
      and owner_id = current_setting('night_shift.player_a')::uuid and not is_test_character)
    or not exists (select 1 from public.characters where id = current_setting('night_shift.character_b')::uuid
      and owner_id = current_setting('night_shift.player_b')::uuid and not is_test_character)
    or not exists (select 1 from public.instances where id = current_setting('night_shift.normal_instance')::uuid
      and gm_id = current_setting('night_shift.gm')::uuid and status = 'recruiting')
    or not exists (select 1 from public.instance_members where id = current_setting('night_shift.member_b')::uuid
      and instance_id = current_setting('night_shift.normal_instance')::uuid
      and user_id = current_setting('night_shift.player_b')::uuid and status = 'pending')
    or not exists (select 1 from public.characters where id = current_setting('night_shift.other_test_character')::uuid
      and is_test_character and test_instance_id <> current_setting('night_shift.flow_instance')::uuid)
    or not exists (select 1 from public.instances where id = current_setting('night_shift.join_instance')::uuid
      and status = 'recruiting' and visibility = 'public' and not test_mode and not is_flow_test)
    or not exists (select 1 from public.instances where id = current_setting('night_shift.flow_instance')::uuid
      and status = 'recruiting' and visibility = 'public' and is_flow_test and not test_mode)
    or exists (select 1 from public.instance_members where user_id = current_setting('night_shift.player_a')::uuid
      and instance_id in (current_setting('night_shift.join_instance')::uuid, current_setting('night_shift.flow_instance')::uuid))
  then raise exception 'Missing or invalid synthetic fixtures'; end if;
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub', current_setting('night_shift.player_a'), true);
select set_config('request.jwt.claims', json_build_object('sub', current_setting('night_shift.player_a'), 'role', 'authenticated')::text, true);
do $$
begin
  if not exists (select 1 from public.characters where id = current_setting('night_shift.character_a')::uuid)
    then raise exception 'Own character not visible'; end if;
  if exists (select 1 from public.characters where id = current_setting('night_shift.character_b')::uuid)
    then raise exception 'Other private character visible'; end if;
  begin
    perform public.apply_to_instance(current_setting('night_shift.join_instance')::uuid,
      current_setting('night_shift.character_b')::uuid);
    raise exception 'RPC accepted foreign character';
  exception when insufficient_privilege then null; end;
  begin
    insert into public.instance_members(instance_id,user_id,character_id,status)
    values (current_setting('night_shift.join_instance')::uuid, current_setting('night_shift.player_a')::uuid,
      current_setting('night_shift.character_b')::uuid,'pending');
    raise exception 'Foreign character accepted';
  exception when insufficient_privilege then null; end;
  begin
    insert into public.instance_members(instance_id,user_id,character_id,status)
    values (current_setting('night_shift.flow_instance')::uuid, current_setting('night_shift.player_a')::uuid,
      current_setting('night_shift.other_test_character')::uuid,'pending');
    raise exception 'Cross-instance test character accepted';
  exception when insufficient_privilege then null; end;
  -- Positive flow application creates a scoped temporary role inside this transaction.
  perform public.apply_to_instance(current_setting('night_shift.flow_instance')::uuid, null);
end $$;
select set_config('request.jwt.claim.sub', current_setting('night_shift.gm'), true);
select set_config('request.jwt.claims', json_build_object('sub', current_setting('night_shift.gm'), 'role', 'authenticated')::text, true);
do $$
begin
  begin
    update public.instance_members set character_id = current_setting('night_shift.character_b')::uuid
    where instance_id = current_setting('night_shift.normal_instance')::uuid;
    raise exception 'Direct GM update permitted';
  exception when insufficient_privilege then null; end;
  perform public.review_instance_member(current_setting('night_shift.member_b')::uuid, 'approve');
end $$;
rollback;
