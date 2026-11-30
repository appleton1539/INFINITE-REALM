-- Restrict direct invocation of internal authorization helpers.
-- RLS policies continue to invoke these as authenticated users.
REVOKE EXECUTE ON FUNCTION private.ir_is_admin() FROM anon;
REVOKE EXECUTE ON FUNCTION private.ir_user_owns_entry(uuid) FROM anon;
