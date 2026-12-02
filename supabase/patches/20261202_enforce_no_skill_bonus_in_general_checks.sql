-- Applied to the production Supabase project on 2026-12-02.
-- General attribute checks no longer accept skill/proficiency bonuses for
-- either player_check or gm_check. GM situational modifiers remain supported
-- within the existing -100..100 bound; player situational modifiers remain
-- blocked by the existing authorization branch.
--
-- The replacement is guarded: it aborts if the expected prior validation
-- block is not present, rather than silently altering an unexpected function.
do $$
declare
  v_def text;
  v_old text := $old$if coalesce(p_skill_bonus,0) not between -100 and 100
     or coalesce(p_situational_modifier,0) not between -100 and 100 then
    raise exception '技能與情境修正值必須介於 -100 至 100。';
  end if;$old$;
  v_new text := $new$if coalesce(p_skill_bonus,0) <> 0 then
    raise exception '一般屬性檢定不使用技能熟練度加值；此參數必須為 0。';
  end if;
  if coalesce(p_situational_modifier,0) not between -100 and 100 then
    raise exception '情境修正值必須介於 -100 至 100。';
  end if;$new$;
begin
  v_def := pg_get_functiondef('private.ir_resolve_instance_attribute_check(uuid,uuid,text,integer,integer,integer,text)'::regprocedure);
  if position(v_old in v_def)=0 then
    raise exception 'Expected validation block not found; migration aborted without changing function.';
  end if;
  v_def := replace(v_def,v_old,v_new);
  execute v_def;
end $$;
