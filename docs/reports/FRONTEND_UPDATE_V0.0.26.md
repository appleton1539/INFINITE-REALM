# INFINITE REALM V0.0.26 更新摘要

## 副本大廳與房間

- Player 視角中的副本卡片不顯示 GM 備註編輯、啟動、刪除或 AI GM 控制。
- 新增「我的副本房間」頁；建立者、待審核報名者與已核准玩家可從大廳進入。
- 房間頁顯示副本資訊、已核准玩家、GM 備註與可用的 AI GM 控制。
- 玩家可撤回待審報名或退出副本；GM 可刪除招募中的副本。進行中的副本保留資料，不允許直接刪除。
- 待審報名也會占用帳號唯一的副本名額；前端提示並由資料庫觸發器防止跨副本重複建立或加入。

## 資料庫 migration

- 新增 `supabase/migrations/20261219185233_instance_room_and_single_membership.sql`。
- Migration 加入建立者／玩家的單一未結束房間限制、玩家離場 RPC，以及私有副本成員讀取已核准名單的權限。
- 請在 `20261219183000_flow_test_player_and_roster.sql` 後套用此 migration；若 `20261219180000_public_gm_notes_and_owner_instance_delete.sql` 尚未套用，也需先依序套用。
- 前端部署前須先套用 migration，否則單一房間限制、退出副本與私有房間名單功能不可用。

## 版本

- 集中版本檔 `version.json` 更新為 `0.0.26`。
