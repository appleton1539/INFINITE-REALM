-- Normalize seven previously audited source components into the common effect schema.
-- Missing parameters remain unresolved; no source is promoted to executable.
update public.combat_effect_specs s
set mechanics = jsonb_set(
  s.mechanics,
  '{effect_components}',
  (
    select jsonb_agg(
      case
        when s.source_id='BOW-005' then
          (t.component - 'resolved_parameters' - 'effect_key')
          || jsonb_build_object(
            'component_key','armor_penetration',
            'effect_key','armor_penetration',
            'resolved_parameters','{}'::jsonb,
            'execution_allowed',false,
            'missing_fields',to_jsonb(ARRAY[
              'penetration_amount_or_ratio',
              'damage_type_scope',
              'duration_or_attack_scope'
            ]::text[])
          )
        else
          (t.component - 'resolved_parameters' - 'effect_key')
          || jsonb_build_object(
            'effect_key',case s.source_id
              when 'KAT-006' then 'armor_break'
              when 'SWR-004' then 'defense_break'
              when 'SPELL-FIR-008' then 'fire_zone'
              when 'SPELL-FIR-010' then 'fire_zone'
              else null
            end,
            'resolved_parameters','{}'::jsonb,
            'execution_allowed',false,
            'missing_fields',to_jsonb(array(
              select distinct x
              from unnest(
                coalesce(array(
                  select jsonb_array_elements_text(
                    coalesce(t.component->'missing_fields','[]'::jsonb)
                  )
                ),ARRAY[]::text[])
                || case s.source_id
                  when 'KAT-006' then ARRAY[
                    'reduction_amount_or_ratio','scope_local_or_global',
                    'duration_or_attack_scope','stack_policy','armor_type_filter'
                  ]::text[]
                  when 'SWR-004' then ARRAY[
                    'affected_defense_modes','reduction_amount_or_ratio',
                    'duration','stack_policy'
                  ]::text[]
                  when 'SPELL-FIR-008' then ARRAY[
                    'target_filter','damage_per_tick_or_formula',
                    'tick_frequency','cover_and_resistance_interaction'
                  ]::text[]
                  when 'SPELL-FIR-010' then ARRAY[
                    'geometry','target_filter','damage_per_tick_or_formula',
                    'tick_frequency','cover_and_resistance_interaction'
                  ]::text[]
                  else ARRAY[]::text[]
                end
              ) as missing(x)
            ))
          )
      end
      order by t.ord
    )
    from jsonb_array_elements(
      coalesce(s.mechanics->'effect_components','[]'::jsonb)
    ) with ordinality as t(component,ord)
  ),
  true
),
updated_at=now()
where s.source_id in (
  'BOW-005','KAT-006','SWR-004','MAR-007',
  'SPELL-FIR-002','SPELL-FIR-008','SPELL-FIR-010'
);
