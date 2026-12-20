-- Keep the original RPC's membership checks and fog filtering intact.
-- Add only the scene key for locations already discovered by the caller.
do $$
begin
  if to_regprocedure('public.get_instance_world_state_base(uuid)') is null
     and to_regprocedure('public.get_instance_world_state(uuid)') is not null then
    alter function public.get_instance_world_state(uuid) rename to get_instance_world_state_base;
  end if;
end
$$;

create or replace function public.get_instance_world_state(p_instance_id uuid)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_result jsonb;
  v_state private.instance_world_states%rowtype;
  v_locations jsonb;
begin
  v_result := public.get_instance_world_state_base(p_instance_id);
  if v_result->>'status' is distinct from 'world_state_loaded' then
    return v_result;
  end if;

  select * into v_state
  from private.instance_world_states
  where instance_id = p_instance_id;
  if not found then return v_result; end if;

  if jsonb_typeof(v_result->'map_state'->'region_map'->'locations') = 'array' then
    select coalesce(
      jsonb_agg(
        case
          when source.item is not null and source.item ? 'scene_key'
            then visible.item || jsonb_build_object('scene_key', source.item->'scene_key')
          else visible.item
        end
        order by visible.ord
      ),
      '[]'::jsonb
    )
    into v_locations
    from jsonb_array_elements(v_result->'map_state'->'region_map'->'locations')
      with ordinality as visible(item, ord)
    left join lateral (
      select original.item
      from jsonb_array_elements(
        case when jsonb_typeof(v_state.region_map->'locations') = 'array'
          then v_state.region_map->'locations' else '[]'::jsonb end
      ) as original(item)
      where original.item->>'x' = visible.item->>'x'
        and original.item->>'y' = visible.item->>'y'
        and original.item->>'discovered' = 'true'
      limit 1
    ) source on true;

    v_result := jsonb_set(
      v_result,
      '{map_state,region_map,locations}',
      v_locations,
      true
    );
  end if;

  return v_result;
end;
$function$;

revoke all on function public.get_instance_world_state(uuid) from public;
grant execute on function public.get_instance_world_state(uuid) to authenticated;

-- Add the authored exploration map to the existing v0.7-dev scenario draft.
-- This does not modify an instance runtime or any player character.
update public.entry_versions
set structured_data = jsonb_set(
  coalesce(structured_data, '{}'::jsonb),
  '{map}',
  $map${"explored":{"world":[],"regions":{"observatory":["1,4"]}},"region_map":{"key":"observatory","tiles":[{"x":0,"y":0,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":1,"y":0,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":2,"y":0,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":3,"y":0,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":4,"y":0,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":5,"y":0,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":6,"y":0,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":7,"y":0,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":8,"y":0,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":9,"y":0,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":10,"y":0,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":11,"y":0,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":0,"y":1,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":1,"y":1,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":2,"y":1,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":3,"y":1,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":4,"y":1,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":5,"y":1,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":6,"y":1,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":7,"y":1,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":8,"y":1,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":9,"y":1,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":10,"y":1,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":11,"y":1,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":0,"y":2,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":1,"y":2,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":2,"y":2,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":3,"y":2,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":4,"y":2,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":5,"y":2,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":6,"y":2,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":7,"y":2,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":8,"y":2,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":9,"y":2,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":10,"y":2,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":11,"y":2,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":0,"y":3,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":1,"y":3,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":2,"y":3,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":3,"y":3,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":4,"y":3,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":5,"y":3,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":6,"y":3,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":7,"y":3,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":8,"y":3,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":9,"y":3,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":10,"y":3,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":11,"y":3,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":0,"y":4,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":1,"y":4,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":2,"y":4,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":3,"y":4,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":4,"y":4,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":5,"y":4,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":6,"y":4,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":7,"y":4,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":8,"y":4,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":9,"y":4,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":10,"y":4,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":11,"y":4,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":0,"y":5,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":1,"y":5,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":2,"y":5,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":3,"y":5,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":4,"y":5,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":5,"y":5,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":6,"y":5,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":7,"y":5,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":8,"y":5,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":9,"y":5,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":10,"y":5,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":11,"y":5,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":0,"y":6,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":1,"y":6,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":2,"y":6,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":3,"y":6,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":4,"y":6,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":5,"y":6,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":6,"y":6,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":7,"y":6,"label":"觀測站通道","blocked":false,"terrain":"corridor","passable":true},{"x":8,"y":6,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":9,"y":6,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":10,"y":6,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":11,"y":6,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":0,"y":7,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":1,"y":7,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":2,"y":7,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":3,"y":7,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":4,"y":7,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":5,"y":7,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":6,"y":7,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":7,"y":7,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":8,"y":7,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":9,"y":7,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":10,"y":7,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false},{"x":11,"y":7,"label":"未開放區域","blocked":true,"terrain":"wall","passable":false}],"title":"第七號觀測站內部","width":12,"height":8,"locations":[{"x":1,"y":4,"key":"S0","name":"外部對接口","symbol":"⌂","scene_key":"S0","discovered":true,"description":"冷白色應急燈在門框上閃爍，外殼留有刮痕，通訊器偶爾傳來金屬敲擊聲。","interactions":[{"type":"investigate","label":"檢查艙門鎖定面板","prompt":"檢查外部對接口的艙門鎖定面板，描述可觀察到的狀態。","description":""},{"type":"activate","label":"檢查外部電源接頭","prompt":"檢查外部電源接頭，嘗試判斷是否能安全恢復備用供電。","description":""}]},{"x":3,"y":2,"key":"S1","name":"接待／醫療區","symbol":"✚","scene_key":"S1","discovered":false,"description":"翻倒的接待桌、散落的醫療器材與離線終端位於緊急照明下。","interactions":[{"type":"investigate","label":"讀取醫療終端","prompt":"檢查醫療終端目前可存取的紀錄；只回報實際讀取到的內容。","description":""},{"type":"search","label":"查閱人員名冊","prompt":"尋找並查閱接待／醫療區的人員名冊或紙本紀錄。","description":""},{"type":"investigate","label":"檢查診斷資料匣插槽","prompt":"檢查診斷資料匣插槽及附近設備，確認是否有可找到的資料載體。","description":""}]},{"x":3,"y":6,"key":"S2","name":"維修通道","symbol":"⚙","scene_key":"S2","discovered":false,"description":"通道局部斷電，維修門受變形支架阻擋，門後傳來微弱敲擊聲。","interactions":[{"type":"investigate","label":"檢查維修終端","prompt":"檢查維修終端與可讀取的維修紀錄。","description":""},{"type":"talk","label":"回應門後的敲擊聲","prompt":"靠近受阻維修門，向門後的人表明身分並嘗試交談。","description":""},{"type":"search","label":"搜尋工具櫃","prompt":"檢查工具櫃與周圍地面，尋找可用的維修工具。","description":""}]},{"x":8,"y":4,"key":"S3","name":"控制室","symbol":"▣","scene_key":"S3","discovered":false,"description":"門禁需要供電或權限；主控台部分螢幕仍亮著，桌面留有值班紀錄。","interactions":[{"type":"investigate","label":"讀取隔離程序歷史","prompt":"檢查控制室終端中的隔離程序歷史，確認可驗證的操作紀錄。","description":""},{"type":"talk","label":"向穹燈查詢設備狀態","prompt":"透過站務 AI 穹燈查詢目前可存取的設備與人員狀態。","description":""},{"type":"investigate","label":"檢查主管語音終端","prompt":"檢查語音紀錄終端是否存在可播放的錄音；未經選擇不得自動播放。","description":""}]},{"x":10,"y":4,"key":"S4","name":"中央觀測廳","symbol":"◎","scene_key":"S4","discovered":false,"description":"環形觀測設備仍在運轉，中央平台上可見一座封閉的資料載具固定座。","interactions":[{"type":"investigate","label":"檢查星核記錄匣固定座","prompt":"檢查觀測主機核心座與星核記錄匣，確認目前能直接觀察到的狀態。","description":""},{"type":"investigate","label":"觀察防衛機器 D-07","prompt":"觀察 D-07 的位置、感測器與可見動作，不預設戰鬥結果。","description":""}]},{"x":11,"y":4,"key":"S5","name":"撤離對接口","symbol":"⇧","scene_key":"S5","discovered":false,"description":"紅色警示燈照亮撤離艙控制台；外部對接口的供電狀態仍需確認。","interactions":[{"type":"activate","label":"檢查撤離艙控制台","prompt":"檢查撤離艙控制台，確認啟動程序、供電與可見警示。","description":""},{"type":"activate","label":"檢查緊急信標","prompt":"檢查緊急信標並評估目前條件是否允許發送訊號。","description":""}]}],"event_triggers":[{"id":"arrive_S1","name":"抵達醫療區","then":{"title":"抵達醫療區","description":"醫療區的緊急照明照亮翻倒的接待桌。離線終端與散落器材映入眼簾；這裡仍有可調查的紀錄。"},"when":{"x":3,"y":2,"type":"location","region_key":"observatory"},"repeat":"once","enabled":true},{"id":"arrive_S2","name":"抵達維修通道","then":{"title":"抵達維修通道","description":"通道深處傳來間歇性的敲擊聲。變形支架卡住一道維修門，附近散落著工具與線纜。"},"when":{"x":3,"y":6,"type":"location","region_key":"observatory"},"repeat":"once","enabled":true},{"id":"arrive_S3","name":"抵達控制室","then":{"title":"抵達控制室","description":"控制室的部分螢幕仍亮著，門禁與主控台狀態並不一致。桌面留有尚未整理的值班紀錄。"},"when":{"x":8,"y":4,"type":"location","region_key":"observatory"},"repeat":"once","enabled":true},{"id":"arrive_S4","name":"抵達中央觀測廳","then":{"title":"抵達中央觀測廳","description":"環形觀測設備持續運轉，中央平台的光帶逐段亮起。資料載具固定座與防衛機器都在視線範圍內。"},"when":{"x":10,"y":4,"type":"location","region_key":"observatory"},"repeat":"once","enabled":true},{"id":"arrive_S5","name":"抵達撤離對接口","then":{"title":"抵達撤離對接口","description":"紅色警示燈在撤離艙外閃爍。控制台仍待檢查；抵達此處不代表撤離程序已經成功。"},"when":{"x":11,"y":4,"type":"location","region_key":"observatory"},"repeat":"once","enabled":true}]},"current_position":{"x":1,"y":4},"current_region_key":"observatory"}$map$::jsonb,
  true
)
where id = 'c93364df-118b-438d-95f5-4d3040114306'
  and status = 'draft';
