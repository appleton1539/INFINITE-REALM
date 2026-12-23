"""Static contract checks only. No PostgreSQL connection or SQL execution."""
from pathlib import Path
import re
import unittest
root = Path(__file__).resolve().parents[1]
binding = (root/"supabase/drafts/20261222000000_member_binding_forward.sql").read_text(encoding="utf8")
runtime = (root/"supabase/drafts/20261222000001_preserve_story_runtime_forward.sql").read_text(encoding="utf8")

class RoundTwoContracts(unittest.TestCase):
    def test_definers_pin_search_path(self):
        for sql in (binding, runtime):
            for match in re.finditer(r"create or replace function ([\w.]+)\([\s\S]*?\bas\s+(?:\$function\$|\$\$)", sql, re.I):
                header = match.group()
                if re.search(r"security definer", header, re.I):
                    self.assertRegex(header, r"(?i)set search_path\s*=\s*''", match.group(1))

    def test_character_writers_are_guarded(self):
        self.assertIn("before update on public.instance_members", binding)
        self.assertIn("private.ir_assert_member_character(new.instance_id, new.user_id, new.character_id)", binding)
        self.assertIn("o.user_id = p_user_id", binding)
        self.assertIn("return private.ir_apply_to_instance(p_instance_id, null)", binding)
        self.assertIn("revoke update on public.instance_members from authenticated", binding)

    def test_atomic_start_and_no_reset(self):
        start = runtime.split("create or replace function public.start_instance_with_runtime", 1)[1].split("$function$;", 1)[0]
        self.assertIn("for update", start)
        self.assertLess(start.index("insert into public.instance_story_runtime"), start.index("update public.instances set status"))
        self.assertIn("'already_initialized',true", start)
        self.assertNotIn("on conflict", start.lower())
        self.assertIn("ir_assert_member_character", start)

    def test_preview_and_context_are_owner_scoped(self):
        self.assertIn("i.gm_id=v_user", runtime)
        self.assertIn("p_user_id is distinct from v_user", runtime)
        self.assertIn("revoke all on function public.start_instance_with_runtime(uuid) from public, anon", runtime)
        self.assertIn("current_user in ('authenticated','anon')", runtime)

    def test_frontend_never_directly_activates(self):
        page = (root/"index.html").read_text(encoding="utf8")
        start = page.split("async function startInstance(", 1)[1].split("function findInstanceStartStatus", 1)[0]
        self.assertIn("startInstanceRuntime", start)
        self.assertNotIn(".update(", start)
        self.assertNotIn("if(!instance.test_mode)", start)

    def test_player_projection_is_explicit(self):
        player = runtime.split("create or replace function public.get_player_instance_story_context", 1)[1]
        self.assertIn("v_scene->'npc_keys'", player)
        self.assertIn("v_player_visible->'npcs'", player)
        projection = player.split("-- Only explicitly player-visible NPCs", 1)[1].split("return jsonb_build_object", 1)[0]
        self.assertNotIn("'memory'", projection)
        self.assertNotIn("'gm_context'", projection)

if __name__ == "__main__":
    unittest.main(verbosity=2)
