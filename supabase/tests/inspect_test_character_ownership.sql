-- Read-only inventory for an authorized isolated copy. Do not infer ownership from a single match.
-- Output contains identifiers. Keep results in the restricted review environment.
select c.id as character_id, c.test_instance_id, c.owner_id,
       count(m.id) as membership_count, count(distinct m.user_id) as user_count,
       count(distinct m.instance_id) as instance_count
from public.characters c
left join public.instance_members m on m.character_id = c.id
where c.is_test_character
group by c.id, c.test_instance_id, c.owner_id
having c.owner_id is not null or c.test_instance_id is null
    or count(distinct m.user_id) <> 1 or count(distinct m.instance_id) <> 1
    or bool_or(m.instance_id is distinct from c.test_instance_id)
order by c.id;

select m.id as membership_id, m.instance_id, m.user_id, m.character_id
from public.instance_members m
join public.instances i on i.id = m.instance_id
join public.characters c on c.id = m.character_id
where (i.test_mode or i.is_flow_test) and
  (not c.is_test_character or c.owner_id is not null or c.test_instance_id is distinct from i.id)
   or (not i.test_mode and not i.is_flow_test and
       (c.is_test_character or c.owner_id is distinct from m.user_id))
order by m.instance_id, m.id;
