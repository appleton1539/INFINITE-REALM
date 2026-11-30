# Supabase database setup and migration safety

## Current baseline

`migrations/0001_initial_schema.sql` is the canonical bootstrap schema for a **new, empty Supabase project**. It describes the current application schema, including the entry/version submission RPC and its private ownership helper.

The connected production project was inspected on 2026-11-30 and reported no recorded application migrations. It already contains application data, so **do not run the bootstrap file against that existing project**. It is not an incremental migration and must not be used to recreate or overwrite production objects.

## Rules before changing the live database

1. Back up/export the existing data and schema first.
2. Compare the live schema, policies, functions, triggers, grants, views, and Storage policies against this baseline.
3. Create a new, forward-only migration for each future schema change; do not rewrite an already-applied migration.
4. Test migrations on a disposable development Supabase project or local Supabase stack.
5. Verify RLS behavior with separate anon, authenticated player, GM, and admin test identities.
6. Never commit Supabase secret/service-role keys or user credentials.
7. Do not mark the existing database as migrated or apply the bootstrap file until a reviewed baseline/adoption plan has been prepared.

## Current application objects

- Tables: `profiles`, `entries`, `entry_versions`, `import_jobs`, `knowledge_chunks`, `audit_logs`
- View: `published_knowledge`
- Private helpers: `ir_handle_new_user`, `ir_is_admin`, `ir_is_gm_or_admin`, `ir_user_owns_entry`
- Submission RPC: `public.submit_entry_with_version`
- Storage bucket: private `character-images`

This file documents the inspected baseline; it is not proof that a clean database replay has passed. A clean-room replay and automated RLS tests are still required.
