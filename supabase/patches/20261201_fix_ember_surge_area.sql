-- Correct the radius on 焰湧's compound burning + armor-break effect.
update public.combat_effect_specs
set mechanics=jsonb_set(mechanics,'{effect_components,0,area}','{"shape":"radius","radius_m":5}'::jsonb,true),
    rule_version=rule_version+1,updated_at=now()
where source_kind='spell' and source_id='SPELL-FIR-011';
