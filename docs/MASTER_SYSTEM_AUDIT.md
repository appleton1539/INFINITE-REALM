# INFINITE REALM 系統盤點

## 範圍與證據

盤點基準為 main `bc75daceef1507ad94b82099b111827b53199432`，PR #32 為 `55e3ee536cf1f1e5521c79c870a44574339886d6`。比較兩者的 27 個變更檔，並閱讀 main 的實際 HTML、JavaScript、SQL、測試及工作流程。PR 是候選方案，尚未合併，也未套用其 SQL 草案。AGENTS.md 在 PR 分支可讀，main 未找到。

以檔案內容靜態掃描得到 117 個 migrations、110 個 patches。兩類 SQL 中以宣告語法辨識到 249 個函式名稱、72 個政策名稱、50 個表名稱及 27 個 trigger 名稱。這是去重後的文字盤點，無法反映 DROP、覆載、動態 SQL、執行順序或正式環境現況。38 個 SQL 檔包含 pg_get_functiondef。前端及 scripts 中找到 91 個字面值 RPC 名稱，部分只有 patch 定義或未找到定義。須以實際 schema 與呼叫參數再驗證。

## 頁面與前端

| 檔案 | 已有能力與待驗證事項 |
| --- | --- |
| index.html | 登入與角色管理、劇本編輯、建立及管理副本、AI 設定與聊天。大型內嵌腳本含 startInstance、refreshAccount、previewRoomStory、askRoom、askTraining。啟動與初始化分離，需檢查各模式及失敗路徑。 |
| play.html | openInstance、renderTestCharacterPicker、loadStory、askAi、loadWorldState、movePartyTo、advanceGameTime，包含 Realtime 訂閱、地圖、事件與 GM 審核。多處直接呼叫 RPC，需驗證重連與並行。 |
| create-instance.html、scripts/create-instance.js | 建立副本表單與多步驟送出。需驗證中途失敗、重複送出及清理策略。 |
| scripts/instance-character-details.js | 房間角色明細介面，資料安全取決於伺服器投影。 |
| instance-game.html、terms.html | 前者為導向入口，後者為條款頁。 |
| docs/index.html、ai-trpg-slides/index.html | 文件與簡報入口，需納入靜態建置檢查。 |
| styles/redesign.css | 共用與響應式樣式，尚無真實手機及桌面操作驗收。 |
| scripts/training_ai_api.js | OpenAI 相容端點正規化、逾時、回應格式及錯誤處理。測試使用替代 fetch。 |

## 資料、安全與副本

- `supabase/migrations/0002_character_profiles.sql` 定義角色資料；`20261130065551_create_instance_core.sql` 定義副本與成員及 RLS，`20261130074000_review_instance_member_rpc.sql` 收緊成員更新權限。政策與 GRANT 必須合併檢查，不能單憑政策判定可寫。
- `20261219223000_private_gm_notes_and_character_details.sql` 的 private.ir_get_instance_room_roster 與公開包裝函式提供角色明細。SECURITY DEFINER 可能繞過一般資料列可見性，需用 A/B/GM 實測其 JSON 欄位，避免私人資料外流。
- `20261218200000_add_developer_test_character_templates.sql`、`20261218203000_add_developer_test_character_picker_rpc.sql`、`20261218230000_use_instance_scoped_temporary_test_characters.sql` 涉及測試角色。測試角色的副本與使用者歸屬需分別證明，舊紀錄不可自行推定。
- main 的 startInstance 與 Runtime 呼叫分離，is_flow_test=true、test_mode=false 路徑有跳過初始化風險。既有 RPC 與狀態變更需一起檢查。PR 的 scripts/instance_start.js 將三模式交給 start_instance_with_runtime，是否可安全執行取決於草案與實際 schema。
- PR 的 `supabase/drafts/20261222000000_member_binding_forward.sql` 新增所有權對照、綁定驗證、投影及 trigger；`20261222000001_preserve_story_runtime_forward.sql` 提議鎖定副本、驗證角色、初始化及保留既有 Runtime。兩者尚未由隔離 PostgreSQL 驗證。既有角色對照須依可信來源人工核對後才可另案回填。
- `20261218210000_add_gm_reviewed_npc_state_proposals.sql` 與 `20261218210000_allow_private_single_player_test_membership.sql` 版本號重複。先核對部署歷史，禁止直接重新編號已部署檔。補丁中的 pg_get_functiondef 與字串取代對格式及版本敏感。

## RPC 與執行順序

靜態搜尋未找到 ensure_flow_test_instance_character、select_developer_test_character、submit_browser_ai_check_suggestion 的明確定義，但 play.html 有呼叫。index.html 使用的 start_combat_encounter、cast_character_spell 等也未找到字面定義。get_ai_combat_context、execute_ai_combat_command、resolve_instance_attribute_check 等定義僅見於 patches。這些結果表示儲存庫契約有待核對，無法據此斷言正式資料庫不存在函式。逐一比對參數名稱、型別、回傳及權限，並檢查 patches 是否曾手動執行。

## 故事與 AI

- `20261218170000_add_single_player_story_runtime_and_zero_reward_test_mode.sql`、`20261218173000_add_ai_story_exchange_persistence.sql`、`20261219150000_add_browser_direct_ai_story_exchange.sql` 定義故事與對話持久化相關契約。main 的 askAi 在瀏覽器呼叫模型，並提交對話或提案。客戶端可偽造內容，應由伺服器驗證可接受的狀態變更。
- `20261219000300_secure_gm_story_context.sql` 與 `20261220120000_add_authoritative_script_event_triggers.sql` 涉及 GM 上下文與事件。NPC 個性、記憶、關係與場景的可見範圍需逐欄驗證。PR 的明確投影仍需測試沒有 NPC 清單或舊劇本格式時的行為。
- play.html 的地圖移動、時間推進及事件面板已有實作；探索資料、重播與同時移動的交易一致性仍待實測。戰鬥及檢定包含 patches 中的伺服器邏輯，部署順序尚未確認。
- Gemini 使用 generateContent，Ollama 與 LM Studio 可走 OpenAI 相容 chat/completions。瀏覽器連線受 CORS、HTTPS 與 loopback 限制。main 的 irSaveRoomAiSession 會暫存金鑰於 sessionStorage，需檢查風險；PR 提議縮短金鑰存活及限制端點。AI GM Relay 有資料庫工作契約，尚未確認可部署且運作的 worker。未執行任何真實模型連線。

## 實際執行

| 基準 | 命令 | 結果 |
| --- | --- | --- |
| main | node --test scripts/test_training_ai_api.mjs | PASS，6 項，使用替代 fetch |
| main | node scripts/check-play-page.mjs | PASS，頁面靜態檢查 |
| main | python scripts/validate_html.py index.html、play.html、create-instance.html | PASS，各頁分別執行 |
| main | node --check scripts/create-instance.js、instance-character-details.js、training_ai_api.js | PASS，各檔分別執行 |
| PR #32 | node --test scripts/test_ai_endpoint.mjs scripts/test_ai_key_lifecycle.mjs scripts/test_instance_start.mjs scripts/test_instance_start_modes.mjs scripts/test_story_flow.mjs scripts/test_training_ai_api.mjs | PASS，26 項，含模擬 RPC 或 fetch |
| PR #32 | python scripts/test_round2_contracts.py；python scripts/test_night_shift_database.py | PASS，分別 6 與 7 項靜態契約測試 |
| SQL | 隔離 PostgreSQL 與 Supabase Auth 權限測試 | BLOCKED，無可用 PostgreSQL、容器或隔離 Supabase |
| 真實模型及瀏覽器 | Gemini、Ollama、LM Studio 實連及雙人瀏覽器測試 | NOT RUN，未提供隔離端點、憑證及測試環境 |

CI `.github/workflows/validate.yml` 執行 redesign 與 HTML 檢查。上述測試不證明正式 RLS、SQL 可執行性或完整遊戲可用。正式資料庫未連線，未執行 migration、寫入或部署。

## PR #32 差異與待審事項

PR 比 main 多 14 個提交，共 27 個變更檔。以下依實際差異分組。

| 檔案 | 差異與審查重點 |
| --- | --- |
| AGENTS.md | 新增開發規範。合併前確認規範適用範圍。 |
| docs/CODEX_READ_ONLY_AUDIT.md、docs/CODEX_AUDIT_REPORT.md、docs/GPT_INDEPENDENT_AUDIT.md | 新增審查要求與歷史報告。報告結論仍須對照程式與實測。 |
| docs/NIGHT_SHIFT_REPORT.md、docs/NIGHT_SHIFT_CHANGELOG.md、docs/NIGHT_SHIFT_TEST_REPORT.md、docs/NIGHT_SHIFT_DATABASE_REVIEW.md、docs/NIGHT_SHIFT_ROUND_2.md | 新增夜間工作紀錄及第二輪驗證說明。 |
| index.html、play.html | 調整啟動、AI 與角色流程。啟動路徑依賴新增 RPC，需先完成 SQL 驗證。 |
| create-instance.html、scripts/create-instance.js | 調整建立副本流程，需測試失敗恢復與重複送出。 |
| scripts/ai_endpoint.js、scripts/instance_start.js | 新增端點與啟動模式檢查。前端檢查無法取代伺服器授權。 |
| scripts/test_ai_endpoint.mjs、scripts/test_ai_key_lifecycle.mjs、scripts/test_instance_start.mjs、scripts/test_instance_start_modes.mjs、scripts/test_story_flow.mjs | 新增離線測試。模擬回應不涵蓋真實供應商與資料庫。 |
| scripts/check_night_shift_database.py、scripts/check_static_site.py、scripts/test_night_shift_database.py、scripts/test_round2_contracts.py | 新增靜態檢查與契約測試，需接入 CI 並另做 SQL 實測。 |
| supabase/drafts/20261222000000_member_binding_forward.sql、supabase/drafts/20261222000001_preserve_story_runtime_forward.sql | 新增綁定及 Runtime 草案。第二份依賴第一份與既有故事 schema，需驗證函式替換簽章、trigger、權限及交易。 |
| supabase/tests/inspect_test_character_ownership.sql、supabase/tests/member_binding_isolation.sql | 新增核對與隔離測試草案。後者需要預先建立合成 fixtures 及身分，尚未執行。 |

PR 草案的 private.ir_assert_member_character、private.ir_validate_member_binding_update、private.ir_validate_instance_member_insert 與 start_instance_with_runtime 是 G1/G2 的優先實測對象。尤其須確認既有角色映射、舊資料觸發時的行為、SQL 函式簽章衝突、SECURITY DEFINER 的執行身分及所有寫入入口。草案檔未進 migrations 目錄，不能假設已部署。

## RPC 缺口清單

以下是 main 的字面 RPC 掃描結果，供建立契約測試。未找到定義的名稱包括 adjust_instance_dice_with_luck、admin_set_profile_role、advance_combat_turn、cancel_character_effect、cast_character_spell、create_character_effect、create_combat_encounter、end_combat_encounter_v2、ensure_flow_test_instance_character、get_technique_execution_status、move_combat_unit、post_combat_message、record_spell_damage_batch、record_spell_effect、resist_character_control、resolve_spell_cast、review_combat_action_request、revive_character_from_death、roll_instance_dice_mode、select_developer_test_character、set_combat_grid_scale、spend_combat_action_points、start_combat_encounter、submit_browser_ai_check_suggestion、tick_character_effect。

僅在 patches 找到宣告的包括 complete_combat_attack_request、decide_skill_execution_review、execute_ai_combat_command、get_ai_combat_context、get_instance_character_luck_reserve、list_skill_execution_reviews、list_skill_spec_editor_catalog、resolve_combat_attack_trusted、resolve_combat_counter_attack_trusted、resolve_combat_damage_roll、resolve_combat_player_defense、resolve_combat_technique_damage、resolve_combat_weapon_damage、resolve_instance_attribute_check、save_skill_spec_draft、submit_skill_execution_review、validate_skill_execution_spec。先確認 patches 的套用紀錄，再決定補齊方式。
