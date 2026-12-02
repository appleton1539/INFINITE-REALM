-- Add GM-managed NPC support while preserving one player character per account.
-- NPC characters have owner_id NULL and is_npc = true.
alter table public.characters alter column owner_id drop not null;
alter table public.characters drop constraint if exists characters_owner_id_key;
create unique index if not exists characters_owner_id_unique_non_npc
  on public.characters(owner_id)
  where owner_id is not null;
alter table public.characters add column if not exists is_npc boolean not null default false;
comment on column public.characters.is_npc is
  'True for GM-managed non-player characters. NPCs have no account owner and are only controlled through GM-authorized encounters.';
