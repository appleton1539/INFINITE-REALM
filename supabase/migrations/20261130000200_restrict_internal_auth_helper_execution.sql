-- Restrict direct invocation of internal authorization helpers.
-- RLS policies use these helpers for authenticated users only.
REVOKE EXECUTE ON FUNCTION private.ir_is_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.ir_is_admin() TO authenticated;
REVOKE EXECUTE ON FUNCTION private.ir_user_owns_entry(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.ir_user_owns_entry(uuid) TO authenticated;
