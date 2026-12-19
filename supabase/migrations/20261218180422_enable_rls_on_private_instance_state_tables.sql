-- Defense in depth for private instance runtime state.
-- No direct client policies are added: authenticated reads/writes continue
-- through narrowly scoped SECURITY DEFINER RPCs that perform their own
-- instance membership / GM authorization checks.
ALTER TABLE private.combat_technique_states ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.combat_technique_state_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.instance_world_states ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.instance_game_clocks ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.instance_time_logs ENABLE ROW LEVEL SECURITY;
