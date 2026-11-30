# Database audit — 2026-11-30

## Scope and safety

Read-only inspection of the connected Supabase project and review of `supabase/migrations/0001_initial_schema.sql` on the `development` branch. No SQL was applied to the connected database. No production data, policies, keys, or settings were changed.

## Live database inventory

- Application tables: `profiles`, `entries`, `entry_versions`, `import_jobs`, `knowledge_chunks`, `audit_logs`.
- View: `published_knowledge`.
- Application trigger: `auth.users` after-insert trigger `ir_on_auth_user_created`, calling `private.ir_handle_new_user()`.
- Private helpers: `ir_handle_new_user()`, `ir_is_admin()`, `ir_is_gm_or_admin()`, `ir_user_owns_entry(uuid)`.
- RPC: `public.submit_entry_with_version(...)`.
- Storage bucket: `character-images`, private, 5 MiB limit, JPEG/PNG/WebP/GIF.
- Extensions observed: `pgcrypto`, `vector` (plus Supabase/platform extensions).
- Migration history reported by the Supabase migration listing: empty.

## Data present at audit time

| Table | Rows |
|---|---:|
| profiles | 2 |
| entries | 19 |
| entry_versions | 15 |
| import_jobs | 0 |
| knowledge_chunks | 0 |
| audit_logs | 1 |

These counts are a point-in-time observation, not a permanent invariant.

## Comparison with the development bootstrap SQL

The bootstrap SQL now includes the key application functions observed in the live database:

- `private.ir_user_owns_entry(uuid)`
- `public.submit_entry_with_version(...)`

The entry-version insert policy calls the private ownership helper to avoid an RLS recursion problem when checking ownership of the parent entry.

The live database's profile INSERT policy is named `admins manage profiles`; the bootstrap policy is named `admins insert profiles`. Their observed conditions are both admin-only. Policy names differ, but this is not by itself a functional discrepancy.

The live `published_knowledge` view matches the intended latest-published-version projection in the bootstrap SQL.

## Important limitations and risks

1. **Migration drift:** the live database has no recorded application migration history. The bootstrap SQL must not be replayed against it.
2. **No clean-room replay yet:** this audit does not prove that the bootstrap SQL succeeds on a new project. A disposable test database is still required.
3. **No automated role tests yet:** anon, authenticated player, GM, and admin behavior must be tested independently, especially profile writes, unpublished content visibility, version submission, and Storage object access.
4. **Policy equivalence is only partly assessed:** the inventory confirms the named policies and expressions, but a full catalog-level comparison of grants, constraints, indexes, ownership, and all object definitions remains outstanding.
5. **Security Advisor:** the prior check reported Leaked Password Protection disabled. Enable it in Supabase Auth settings after reviewing the impact on existing sign-in flows.

## Next safe steps

1. Create or designate a zero-cost isolated test environment; do not create a paid resource without reviewing its quoted cost.
2. Run the bootstrap SQL only in that isolated empty environment.
3. Add automated RLS tests for anon/player/GM/admin.
4. Prepare a separate, forward-only adoption migration for the existing live database after a backup and full schema diff.
5. Only apply reviewed migrations to production with explicit approval.

## Not done

- No production migration was applied.
- No production rows were edited or deleted.
- No Supabase project or branch was created.
- No secrets or service-role keys were added to the repository.
