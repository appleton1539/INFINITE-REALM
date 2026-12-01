update public.combat_effect_specs
set implementation_status='gm_only',
    mechanics=jsonb_build_object('execution_blocked',true,'requires_gm_adjudication',true),
    ai_policy='GM_ONLY: This EX / world-rule effect requires explicit GM adjudication and a predeclared scenario ruling. AI must not calculate, trigger, or invent any outcome.',
    updated_at=now()
where source_kind='spell'
  and source_id in ('SPELL-CMP-004','SPELL-HOL-005','SPELL-OTH-001');