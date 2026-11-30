-- Add the explicit highest-privilege account role.
-- Kept in its own migration because PostgreSQL requires the new enum value
-- to be committed before it can be used by later statements.
alter type public.ir_role add value if not exists 'super_admin';
