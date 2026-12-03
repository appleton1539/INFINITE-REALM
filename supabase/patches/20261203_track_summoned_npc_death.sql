-- Track summoned NPC death separately from dismissal.
alter table private.summoned_entities
  add column if not exists dead_at timestamptz;

CREATE OR REPLACE FUNCTION private.ir_mark_summoned_npc_dead()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ begin update private.summoned_entities set status='dead',dead_at=coalesce(dead_at,now()) where summoned_character_id=new.id and status='active'; return new; end; $function$
;

revoke all on function private.ir_mark_summoned_npc_dead() from public,anon,authenticated;

drop trigger if exists trg_ir_mark_summoned_npc_dead on public.characters;
create trigger trg_ir_mark_summoned_npc_dead
after update of character_data on public.characters
for each row
when (
  coalesce((new.character_data#>>'{derived_stats,dead}')::boolean,false)
  and not coalesce((old.character_data#>>'{derived_stats,dead}')::boolean,false)
)
execute function private.ir_mark_summoned_npc_dead();
