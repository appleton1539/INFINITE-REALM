"""Static checks of the proposed draft. These do not exercise PostgreSQL or RLS."""
from pathlib import Path
import re
import unittest

root = Path(__file__).resolve().parents[1]
draft = (root / "supabase/drafts/20261222000000_member_binding_forward.sql").read_text(encoding="utf8")

class DraftContractTests(unittest.TestCase):
    def test_no_bulk_data_changes(self):
        self.assertNotRegex(draft.lower(), r"\b(delete\s+from|truncate|drop\s+table)\b")

    def test_direct_member_update_revoked(self):
        self.assertIn("revoke update on public.instance_members from authenticated", draft)
        self.assertIn("before update on public.instance_members", draft)

    def test_binding_checks_cover_modes(self):
        for text in ("c.owner_id is distinct from p_user_id", "c.test_instance_id is distinct from i.id",
                     "developer_test_instance_access", "流程測試只能使用此副本專用角色"):
            self.assertIn(text, draft)

    def test_developer_character_is_scoped(self):
        function = draft.split("create or replace function private.ir_create_developer_test_character", 1)[1].split("$function$;", 1)[0]
        self.assertIn("is_test_character, test_instance_id", function)
        self.assertIn("true,\n    p_instance_id", function)
        self.assertNotIn("v_instance.scenario_entry_id,\n    'active'", function)

    def test_roster_checks_bindings_and_projects(self):
        roster = draft.split("create or replace function private.ir_get_instance_room_roster", 1)[1].split("$function$;", 1)[0]
        self.assertIn("c.owner_id = m.user_id", roster)
        self.assertIn("c.test_instance_id = m.instance_id", roster)
        self.assertIn("case when v_is_gm or m.user_id = v_user_id", roster)

    def test_selection_limited_to_recruiting(self):
        selection = draft.split("create or replace function private.ir_select_developer_test_character", 1)[1].split("$function$;", 1)[0]
        self.assertIn("i.status <> 'recruiting'", selection)
        self.assertIn("a.user_id = actor and a.is_active", selection)
        self.assertIn("where id = m.id", selection)

    def test_temporary_ownership_is_registered_and_checked(self):
        self.assertIn("create table private.instance_test_character_owners", draft)
        self.assertIn("o.user_id = p_user_id", draft)
        self.assertEqual(draft.count("insert into private.instance_test_character_owners("), 4)
        self.assertIn("members read scoped test characters", draft)

if __name__ == "__main__":
    unittest.main(verbosity=2)
