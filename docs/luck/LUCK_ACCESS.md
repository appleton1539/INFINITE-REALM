# 副本角色運氣儲備讀取權限

## 目的
修正 GM 對副本內其他玩家角色執行正式檢定時，前端直接讀取 `characters.luck_reserve` 會受到角色資料 RLS 限制，導致 Luck 調整控制無法顯示的問題。

## 實作
- 新增 `private.ir_get_instance_character_luck_reserve(uuid, uuid)`，只回傳指定角色的 `character_id` 與 `luck_reserve`。
- 函式要求有效登入、指定副本為 active、角色為 active，且角色必須是該副本 `instance_members.status='approved'` 的成員。
- 角色本人只能讀取自己的儲備；副本 GM／管理員可讀取該副本內已核准角色的儲備。
- 私有函式採 `SECURITY DEFINER`、空 `search_path`，並明確限定查詢欄位與授權條件；僅 authenticated 可執行，anon/PUBLIC 不可執行。
- 新增 `public.get_instance_character_luck_reserve(uuid, uuid)` 作為 `SECURITY INVOKER` RPC wrapper；僅 authenticated 可執行。
- 前端 `renderLuckAdjustmentControl()` 改用此 RPC，不再直接對 `characters` 表查詢 `luck_reserve`。

## 驗證
- 正式 Supabase 函式定義、`search_path` 與 ACL 已查核。
- anon EXECUTE=false；authenticated EXECUTE=true（私有函式只供 wrapper 呼叫，public wrapper 供登入使用）。
- 未登入呼叫測試確實被拒絕，錯誤為「請先登入」。
- Security Advisor 未新增 finding；既有 6 項 private schema RLS no-policy INFO 與 1 項 leaked password protection WARN 維持原狀。
- 目前資料庫沒有 active instance／approved member 測試資料，因此尚無法用真實 GM／玩家帳號完成正向授權 E2E 測試。

## 狀態
資料庫函式與前端呼叫已部署到正式專案及 GitHub。需待建立測試副本並核准成員後，驗證 GM 可讀取副本成員儲備、玩家僅能讀取本人儲備，以及非成員／非 GM 被拒絕。
