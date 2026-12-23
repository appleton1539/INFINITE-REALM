# GPT 第二輪獨立審查報告

- 專案：INFINITE REALM／無限輪迴
- Repository：`appleton1539/INFINITE-REALM`
- 審查分支：`docs/ai-collaboration-bootstrap`
- 審查基準：Codex 報告快照 `e8eaab5df1a63c03f20a383ee9beadb640551892`；程式碼基底 `bc75daceef1507ad94b82099b111827b53199432`
- 審查方式：GitHub 原始碼與 SQL 靜態追蹤；未連線正式 Supabase，未執行 SQL／migration，未進行真實帳號攻擊測試。

## 摘要

GPT 獨立檢查後，確認 Codex 提出的三項 P0 方向都有具體程式碼依據。其中角色資料越權風險及測試角色 RPC 契約錯配尤其明確。這些是靜態程式碼結論，尚不能替代對目前遠端資料庫實際 schema、RLS 與 triggers 的驗證。

## 1. P0：房間成員 UPDATE 權限可能讓 GM 替換角色綁定

**判定：高度可信的安全風險；需要隔離資料庫與兩個帳號做驗證。**

依據：

- `supabase/migrations/20261130065551_create_instance_core.sql` 建立 `gms review instance membership` UPDATE policy。其 `USING`／`WITH CHECK` 主要確認操作者是該副本 GM／管理員及 `member_role='player'`，沒有將可更新欄位限制為審核狀態，也沒有在 UPDATE 時驗證 `character_id` 必須屬於該席位的 `user_id`。
- 同檔案的 `ir_validate_instance_member_insert()` 是 BEFORE INSERT trigger，不能保護既有列的角色 ID 更新。
- `20261219185233_instance_room_and_single_membership.sql` 的 BEFORE INSERT OR UPDATE trigger `ir_enforce_single_instance_membership()` 只檢查單一房間限制；它沒有驗證角色所有權。
- `20261219211000_instance_member_blocks_and_reapplication.sql` 的 BEFORE INSERT OR UPDATE trigger 只檢查是否遭封鎖，沒有驗證角色所有權。
- `20261219223000_private_gm_notes_and_character_details.sql` 的 `private.ir_get_instance_room_roster()` 是 SECURITY DEFINER，會依成員列的 `character_id` join `characters`，並回傳角色資料投影。該函式不會因呼叫者沒有直接讀取該角色的 RLS 權限而自動遮蔽該筆資料。

**風險路徑：** 若上述 policy／trigger 仍是遠端實際狀態，副本 GM 可能更新自己副本的成員列，將 `character_id` 指向其他帳號的角色；房間名單的 SECURITY DEFINER 投影再回傳該角色欄位。

**修復方向：**

1. 將成員列一般 UPDATE 權限收斂，避免 GM 直接更新 `character_id`、`user_id`、`instance_id`。
2. 審核狀態變更只透過受控 RPC；角色綁定變更另設明確 RPC。
3. 在資料庫層對 INSERT 與 UPDATE 都驗證角色歸屬、測試角色副本範圍、席位使用者及副本模式。
4. 房間名單投影只回傳該房間成員所需資料，並明確定義玩家與 GM 各自可見欄位。
5. 建立玩家 A／玩家 B／GM 三方隔離測試，嘗試跨帳號 character_id 綁定並確認被拒絕。

## 2. P0：Migration 版本重複

**判定：已由 migration 目錄確認。**

在分支的 `supabase/migrations/` 目錄共讀到 117 個 migration 檔案，以下兩個檔案使用相同版本前綴 `20261218210000`：

- `20261218210000_add_gm_reviewed_npc_state_proposals.sql`
- `20261218210000_allow_private_single_player_test_membership.sql`

這會使依賴版本時間戳排序／追蹤的 migration 流程存在歧義。不能僅憑檔名判定遠端已套用哪一份，也不能直接改名或重跑已部署 migration。

**修復方向：** 先唯讀取得 Supabase migration history，對照遠端 schema 與兩份 SQL 的實際套用狀態；再制定新的、唯一版本號的向前修復 migration。不要修改已套用 migration 的歷史內容。

## 3. P0：測試角色建立與遊戲頁 RPC／欄位契約不一致

**判定：已在程式碼中確認呼叫端與已讀取 migration 定義不一致。**

### 3.1 開發者測試角色缺少副本綁定欄位

- `20261218230000_use_instance_scoped_temporary_test_characters.sql` 中的 `private.ir_create_developer_test_character()` 建立角色時，INSERT 欄位包含 `owner_id, source_entry_id, status, character_data, portrait_path, is_npc, is_test_character`，沒有寫入 `test_instance_id`。
- `20261219183000_flow_test_player_and_roster.sql` 新增 `characters.test_instance_id`，並只對當時已存在的測試角色做一次性回填；這不會自動替未來由舊函式建立的角色補值。
- `play.html` 讀取角色後，對測試副本要求 `is_test_character=true` 且 `test_instance_id === instance.id`。不符合便會走修復分支。

因此，使用該開發者測試角色建立函式新增的角色，可能因 `test_instance_id` 為 NULL 而被遊戲頁拒絕。

### 3.2 前端呼叫名稱與 SQL 公開 RPC 名稱不一致

`play.html` 的修復路徑呼叫：

- `ensure_flow_test_instance_character`
- `select_developer_test_character`

但檢查相關 migrations 找到的公開函式為：

- `add_flow_test_instance_player`（包裝 `private.ir_add_flow_test_instance_player`）
- `create_developer_test_character`（包裝 `private.ir_create_developer_test_character`）

已檢查的 migration 中沒有看到前端所呼叫的上述兩個名稱。這表示在該快照下，角色修復分支可能回報 RPC 不存在。需要再對照遠端 `pg_proc` 清單，排除是否有未納入 Repository 的手動建立函式。

### 3.3 流程測試角色的部分改善已存在

`20261219183000_flow_test_player_and_roster.sql`、`20261219204900_allow_flow_test_players_without_formal_characters.sql` 及 `20261221190000_force_flow_test_temporary_character.sql` 已建立／調整流程測試專用臨時角色，並寫入 `test_instance_id`。因此不能將「所有測試角色建立都缺欄位」一概而論；目前明確問題集中在開發者測試角色建立函式與前端修復 RPC 契約。

**修復方向：**

1. 先定義一般副本、流程測試、開發者測試三種模式的正式契約。
2. 統一 SQL RPC 名稱與前端呼叫，避免只改前端或只改 SQL。
3. 所有臨時角色建立路徑都必須寫入 `test_instance_id`，並由資料庫 trigger／RPC 驗證。
4. 開發者測試角色來源欄位需一併檢查；多個測試副本共用同一劇本時，不應因 `source_entry_id` 唯一限制互相衝突。
5. 測試角色切換、重新進入、角色不存在、舊 membership 修復及正式角色保護。

## 4. 其他已確認的 migration 脆弱點

**判定：原始 SQL 的字串錨點確實對空白格式敏感。**

`20261218193000_allow_private_draft_scripts_in_developer_test_runtime.sql` 使用 `pg_get_functiondef()` 讀取函式定義後，透過 `position()` 尋找精確 SQL 片段再 `replace()`。

其中對 `public.get_ai_story_context(uuid,uuid)` 的檢查期待 `ev.status = 'published'::public.ir_status`，但已讀取的 `20261218170000_add_single_player_story_runtime_and_zero_reward_test_mode.sql` 函式原始條件寫成 `ev.status='published'::public.ir_status`。若 `pg_get_functiondef()` 保留該函式 body 的原始空白，這個錨點便找不到並使 migration 中止。

這項判定仍需在隔離 PostgreSQL 中以實際 `pg_get_functiondef()` 輸出驗證；不可在正式資料庫試跑。

## 5. 目前尚未證實的事項

- 遠端 Supabase 是否已套用所有這些 migrations。
- 遠端是否存在 Repository 中找不到的手動 RPC／trigger／policy。
- 實際 RLS、GRANT、trigger 順序與 SECURITY DEFINER 函式的部署定義。
- 角色越權路徑能否在現行遠端資料庫以真實測試帳號重現。
- migration 版本重複是否已造成該專案 migration runner 的實際失敗。
- 動態 migration 在目標 PostgreSQL 版本的實際執行結果。
- GitHub Pages 正式部署與瀏覽器端 E2E。

## 6. GPT 建議的處理順序

1. **先封住角色綁定越權面**：先完成 RLS／RPC 設計與隔離測試，不要先調整前端。
2. **建立 migration/schema 基準**：唯讀盤點遠端 migration history、schema、policies、triggers、functions，再提出修復計畫。
3. **統一測試角色契約**：把三種副本模式的角色建立／選擇／綁定／重新進入整理成單一表格與一致 RPC。
4. **最後處理副本啟動與 AI GM**：避免在權限與資料模型未穩定前擴大修改。

## 7. 本次操作紀錄

- 僅讀取 GitHub Repository 檔案與目錄。
- 沒有修改程式碼或 SQL。
- 沒有執行 migration、遠端 SQL、資料更新或刪除。
- 沒有修改正式分支、合併 PR 或部署。
