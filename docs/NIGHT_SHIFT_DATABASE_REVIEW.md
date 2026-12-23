# 夜班資料庫審查

## 第二輪 RPC 與啟動草案審查

### 角色寫入路徑

| 函式 | 寫入與控制 |
|---|---|
| `private.ir_apply_to_instance(uuid,uuid)` | 重新申請可更新 character_id。草案固定 actor 為 auth.uid，正式角色檢查 owner，流程角色建立時登記所有權。UPDATE trigger 限本人已退出／拒絕／移除後回 pending。 |
| `private.ir_apply_to_flow_test_instance(uuid)` | 舊公開 wrapper 原本另建角色。草案改委派至統一申請，僅允許公開流程副本。 |
| `private.ir_add_flow_test_instance_player(uuid)` | 房主自用流程測試角色建立／重加入，保留已有且歸屬已確認的角色；不替換不符角色。 |
| `private.ir_create_developer_test_character(uuid,text)`、`private.ir_select_developer_test_character(uuid,text)` | 驗證授權、單人測試、副本範圍及本人。切換限招募中，建立新臨時角色並登記，保留舊角色。 |
| `private.ir_review_instance_member`、`private.ir_remove_instance_member`、`private.ir_leave_instance`、`private.ir_block_instance_member` | 更新狀態，不直接替換角色。重新核准仍由 UPDATE trigger 驗證。舊 flow rejoin 亦僅更新狀態，無對照時會拒絕。 |

盤點依據為 migrations、patches 與兩份草案中的 instance_members INSERT／UPDATE。遠端手動函式與 grants 待查。既有 `20261130074000` 已撤銷 authenticated UPDATE；草案保留撤銷並移除舊 policy。新增 DEFINER 固定空 search_path，使用 auth.uid 及明確授權。私有對照表啟用 RLS 並撤銷一般角色權限。

### 啟動依賴與失敗恢復

1. 先核對 migration history、重複版本 20261218210000、patch 物件與動態 SQL。既有歷史不可改寫。
2. 隔離環境建立必要 schema、RPC、角色與合成帳號。核對第一份草案的角色對照及 trigger。
3. 第二份草案依賴 `private.ir_assert_member_character`、`instance_story_runtime`、`scenario_gm_secrets` 與已發布 S0。三種模式鎖定同一副本列。建立 Runtime 與 active 更新在同一交易；錯誤會回滾。既有 active Runtime 只回傳目前狀態。
4. 新 trigger 拒絕一般客戶端直接切 active、招募後改模式、進行中換劇本或退回招募。需在隔離環境驗證 SECURITY INVOKER 的 current_user 行為及既有 RPC 相容性。
5. 兩份草案均未執行，不能當成可直接部署的 migration。若需回滾，先保存 schema／函式／grants 與對照，制定向前修復，禁止恢復廣泛 UPDATE。

第二份草案將 `get_gm_browser_story_preview_context` 與 `get_ai_story_context` 限定為本人 GM 可讀，並統一使用已發布劇本。玩家上下文僅增加明確列於公開 NPC 清單且位於當前場景的狀態與位置。現有故事提案 RPC 的測試模式限制仍需獨立驗證。

### 舊資料核對

`supabase/tests/inspect_test_character_ownership.sql` 僅提供唯讀候選與衝突查詢，尚未執行。單一席位對應不足以證明原始所有權。應以可信的建立稽核、授權紀錄及人工核准核對角色、使用者、副本。孤立、跨副本、多人共用或無來源者列為待處理。

第一份草案目前在同一交易建立空對照表並啟用驗證。正式採用前需拆出建表與經核准的回填階段，再啟用驗證。不得從現有 membership 自動推定所有權。對照未完成時既有測試角色會被拒絕，故目前不能直接套用。

## 第一輪歷史紀錄

## 狀態

P0 仍需隔離 PostgreSQL／Supabase 驗證。兩份 SQL 位於 `supabase/drafts/`，尚未放入自動 migration 目錄，也未執行。不可直接套用正式環境。

## 已確認的原始碼契約

- `20261130065551_create_instance_core.sql` 建立寬鬆的 GM UPDATE policy 與初始表授權。後續 `20261130074000_review_instance_member_rpc.sql` 已撤銷 authenticated 的 UPDATE。若此撤銷已生效且沒有其他授權，單靠該 policy 無法直接更新。先前報告 R1 的可利用性推論應以此修正。正式 grants 與手動變更仍待查證。
- `private.ir_validate_instance_member_insert()` 只處理 INSERT。現有多個 SECURITY DEFINER 審核、退出及重申請函式會更新席位。應對這些路徑一併驗證角色歸屬。
- `private.ir_get_instance_room_roster(uuid)` 在既有版本回傳其他成員的完整角色投影。草案限本人與房主取得詳細資料，其他成員僅取得姓名、稱號及立繪。
- `private.ir_create_developer_test_character(uuid,text)` 原先未寫入 `test_instance_id`，並使用劇本 ID 作為有唯一限制的 `source_entry_id`。草案寫入副本 ID，來源欄位設為 NULL，避免不同副本互相衝突。
- `private.ir_apply_to_instance(uuid,uuid)` 原先在流程測試中仍可選正式角色。草案強制使用副本專用角色。既有不符席位不會自動替換。
- `private.ir_add_flow_test_instance_player(uuid)` 草案保留已正確綁定的席位，遇到舊的不符席位則回報錯誤。
- 草案新增私有 `instance_test_character_owners`，將臨時角色、副本、使用者三者連結。建立角色的四條路徑在同一交易寫入對應。直接讀取政策及名單投影檢查此對應。
- 新的 `public.select_developer_test_character(uuid,text)` 僅允許授權者在招募期間切換自己的開發者測試角色。舊角色保留，不覆寫正式角色。遊戲頁切換功能依賴此草案。
- 新的 `private.ir_validate_member_binding_update()` 阻止席位身份變更及他人換角。離開、拒絕與移除仍可執行。既有資料未自動回填，未確認的綁定在後續操作會被拒絕。
- `20261222000001_preserve_story_runtime_forward.sql` 對 `gm_start_ai_story_runtime` 加入鎖定及已初始化檢查，限制原本的測試副本範圍。一般副本的初始化契約仍未解決。

## Migration 基準與依賴

實際掃描 117 份 migrations、110 份 patches。執行 `python scripts/check_night_shift_database.py` 可重現清單。掃描以字面 RPC 與 SQL 函式宣告比對，無法解析動態 SQL、覆載簽章或遠端手動物件。

1. 先由有權限的維護者唯讀匯出 migration history、`pg_proc`、`pg_policies`、`information_schema.role_table_grants`、trigger 定義及欄位／索引。對照目前版本與實際遠端差異。
2. `20261218210000_add_gm_reviewed_npc_state_proposals.sql` 與 `20261218210000_allow_private_single_player_test_membership.sql` 使用相同版本。須依實際 history 判定缺少哪些物件。不可任意改名或重跑已部署的歷史檔案。
3. 確認 patches 中的 `characters.is_npc`、`combat_effect_specs`、`combat_effect_definitions`、`combat_defense_requests`、`private.combat_damage_events` 等依賴。部分戰鬥 RPC 只在 patches 找到。空環境重建需先制定經審查的基準，不可直接把全部 patches 依檔名順序執行。
4. `20261218193000_allow_private_draft_scripts_in_developer_test_runtime.sql` 使用 `pg_get_functiondef` 與精確字串替換。原始函式中的 `ev.status='published'` 與錨點空白不同，需在隔離 PostgreSQL 驗證實際輸出。其他動態修改由掃描器列出。
5. 先驗證 `instances`、`characters`、`instance_members`、`developer_test_instance_access`、`instance_test_character_templates`、`test_instance_id`、`is_flow_test` 與既有 RPC 簽章。確認正式角色與測試角色數量、重複及不一致紀錄。
6. 經 GPT 核准後，為私有所有權表制定獨立、可稽核的既有資料對照。只有經確認的角色／使用者／副本組合可回填。草案刻意沒有推測性回填。沒有完成此步時，既有測試席位會被拒絕，不能直接上線。
7. 在隔離環境依序驗證成員綁定草案、角色建立／重申請／審核／移除、RLS 與投影，接著驗證 Runtime 草案及前端。確認一般副本啟動、重試與版本衝突後才規劃正式 migration。

## RPC 與資料差異

掃描列出 `submit_browser_ai_check_suggestion` 等未找到公開定義的呼叫。 `ensure_flow_test_instance_character` 已從遊戲頁自動修復路徑移除。 `select_developer_test_character` 僅在本次草案定義，部署前不可用。 `execute_ai_combat_command`、`get_ai_combat_context`、`resolve_instance_attribute_check` 等只在 patches 找到。其餘清單請執行掃描器。 `docs/DATABASE_ARCHITECTURE.md` 主要描述早期角色模型，未完整涵蓋副本、測試、Runtime 與戰鬥。

## 回滾與驗證

- 草案有交易邊界。未驗證前不應套用。套用後若需回滾，先停止相關寫入並備份 schema、權限、函式及所有權對照，再以新的向前修復 migration 恢復經審查的函式。不得盲目恢復廣泛 UPDATE 或刪除對照表。
- `supabase/tests/member_binding_isolation.sql` 為 psql 草案，限定 loopback 且資料庫名為 `ir_audit_test`，使用預先建立的合成測試帳號與副本，最後 ROLLBACK。所需變數與前置條件見檔案開頭。
- 還需測試正常審核、退出、封鎖、重新加入、測試角色切換、授權撤銷、並行加入、舊資料與失敗回復。未取得隔離環境前，所有 PostgreSQL／RLS 結果均為 BLOCKED。
