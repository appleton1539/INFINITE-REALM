# 法術與戰技逐項驗證清單（即時資料庫匯出）

- 匯出日期：2026-12-16
- 資料來源：Supabase `public.combat_effect_specs` + `private.ir_validate_skill_execution_spec(id)`
- 規格總數：137（法術 95、戰技 42）
- 本表每列為資料庫當下驗證結果；「阻擋數」是該技能 blocker 數量，僅列出前 3 項作摘要。完整 blocker 請以規格編輯器／驗證器輸出為準。
- 本表不代表技能已啟用；目前 0/137 通過完整驗證。

| 類型 | 技能 ID | 名稱 | 實作狀態 | execution_allowed | 阻擋數 | 主要阻擋原因（最多 3 項） |
|---|---|---|---|---|---:|---|
| spell | SPELL-ARC-001 | 占卜 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-ARC-002 | 祕法智力 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-ARC-003 | 冥想 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-ARC-004 | 閃現 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-ARC-005 | 大空間扭曲傳送術 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-ARC-006 | 招喚餐點 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-ARC-007 | 空間袋 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-ARC-008 | 魔力偵查 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-ARC-009 | 混亂術 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-ARC-010 | 奧術護盾 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-ARC-011 | 法術反制 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-ARC-012 | 瞬念施法 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-ARC-013 | 法力洪流 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-ARC-014 | 魔爆術 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-ARC-015 | 隱身術 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-CMP-001 | 地獄浮現 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-CMP-002 | 萬鈞聖雷 | needs_specification | false | 13 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key |
| spell | SPELL-CMP-003 | 熾雷光刃 | needs_specification | false | 25 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key |
| spell | SPELL-CMP-004 | 三十又十九之死 | gm_only | 未設定 | 3 | GM-only 技能不可自動執行；missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-FIR-001 | 點燃 | needs_specification | false | 14 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key |
| spell | SPELL-FIR-002 | 火焰射線 | needs_specification | false | 5 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true；效果元件 continuous_fire_beam_damage 未明確核准執行 |
| spell | SPELL-FIR-003 | 烈焰焚化 | needs_specification | false | 14 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key |
| spell | SPELL-FIR-004 | 火球術 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-FIR-005 | 焰矢術 | needs_specification | false | 14 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key |
| spell | SPELL-FIR-006 | 炎爆術 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-FIR-007 | 紅蓮新星 | needs_specification | false | 14 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key |
| spell | SPELL-FIR-008 | 烽火連城 | needs_specification | false | 12 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true；效果元件 fire_wall_hazard 未明確核准執行 |
| spell | SPELL-FIR-009 | 炎龍之息 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-FIR-010 | 烈焰風暴 | needs_specification | false | 12 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true；效果元件 fire_storm_area_damage 未明確核准執行 |
| spell | SPELL-FIR-011 | 焰湧 | needs_specification | false | 25 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key |
| spell | SPELL-FIR-012 | 熾燃升騰 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-FIR-013 | 焚空 | needs_specification | false | 24 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key |
| spell | SPELL-HOL-001 | 照明術 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-HOL-002 | 治療術 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-HOL-003 | 淨化術 | needs_specification | false | 2 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-HOL-004 | 聖化 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-HOL-005 | 天國神判 | gm_only | 未設定 | 3 | GM-only 技能不可自動執行；missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-HOL-006 | 薩埵十二惡皆空 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-ICE-001 | 寒冰箭 | needs_specification | false | 12 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key |
| spell | SPELL-ICE-002 | 冰霜新星 | needs_specification | false | 13 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key |
| spell | SPELL-ICE-003 | 寒冰屏障 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-ICE-004 | 結冰 | needs_specification | false | 2 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-ICE-005 | 凝結 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-ICE-006 | 凝結之氣 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-ICE-007 | 零度扼殺 | needs_specification | false | 15 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key |
| spell | SPELL-LGT-001 | 電弧 | needs_specification | false | 12 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key |
| spell | SPELL-LGT-002 | 千雷怒嘯 | needs_specification | false | 13 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key |
| spell | SPELL-LGT-003 | 閃電箭 | needs_specification | false | 13 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key |
| spell | SPELL-LGT-004 | 閃電鏈 | needs_specification | false | 13 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key |
| spell | SPELL-LGT-005 | 落雷術 | needs_specification | false | 13 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key |
| spell | SPELL-LGT-006 | 充能 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-LGT-007 | 雷神天明閃 | needs_specification | false | 22 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key |
| spell | SPELL-NAT-001 | 土牆 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-NAT-002 | 大地傀儡 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-NAT-003 | 浩然森羅 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-NAT-004 | 青山不語 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-NAT-005 | 藤鞭 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-NAT-006 | 岩崩 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-NAT-007 | 枯海狂沙 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-NAT-008 | 地震 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-OTH-001 | 萬咒皆終 | gm_only | 未設定 | 3 | GM-only 技能不可自動執行；missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-001 | 影斗篷 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-002 | 暗影之力 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-003 | 亡者復甦 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-004 | 靈魂石 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-005 | 暗影箭 | needs_specification | false | 2 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-006 | 製作治療石 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-007 | 製作靈魂之井 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-008 | 止心術 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-009 | 死亡之門 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-010 | 暗影斗篷 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-011 | 恐懼術 | needs_specification | false | 2 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-012 | 恐懼嚎叫 | needs_specification | false | 2 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-013 | 屍爆術 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-014 | 骨槍 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-015 | 骨矛 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-016 | 虛弱詛咒 | needs_specification | false | 2 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-017 | 侵蝕 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-018 | 終焉的倒數計時 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-019 | 褻瀆 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-SHD-020 | 死告天使 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-WAT-001 | 泥沼 | needs_specification | false | 2 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-WAT-002 | 水之鎖 | needs_specification | false | 1 | mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-WAT-003 | 控水術 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-WAT-004 | 祈雨 | needs_specification | false | 2 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-WAT-005 | 洛水驚鴻 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-WAT-006 | 碧海潮生 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-WAT-007 | 水槍 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-WAT-008 | 水之波動 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-WAT-009 | 激流葬 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-WAT-010 | 驅水 | needs_specification | false | 12 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key |
| spell | SPELL-WND-001 | 引風術 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-WND-002 | 風刃 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-WND-003 | 上升氣流 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| spell | SPELL-WND-004 | 順風 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | BOW-001 | 穩定射擊 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | BOW-002 | 快速連射 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | BOW-003 | 蓄力射擊 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | BOW-004 | 牽制箭 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | BOW-005 | 穿甲箭 | needs_specification | false | 9 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；效果元件 armor_penetration 未明確核准執行 |
| technique | BOW-006 | 扇面散射 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | BOW-007 | 魔矢狙擊 | needs_specification | false | 11 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；第 1 個效果元件缺少 component_key |
| technique | KAT-001 | 拔刀斬 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | KAT-002 | 回身斬 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | KAT-003 | 斷筋斬 | needs_specification | false | 2 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| technique | KAT-004 | 居合架勢 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | KAT-005 | 月輪斬 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | KAT-006 | 破甲居合 | needs_specification | false | 11 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；效果元件 armor_break 未明確核准執行 |
| technique | KAT-007 | 影月斷 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | MAR-001 | 直拳 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | MAR-002 | 低踢 | needs_specification | false | 2 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| technique | MAR-003 | 肘擊 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | MAR-004 | 摔投 | needs_specification | false | 2 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| technique | MAR-005 | 關節制壓 | needs_specification | false | 2 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| technique | MAR-006 | 連環拳 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | MAR-007 | 鐵布衫 | needs_specification | false | 6 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true；效果元件 physical_damage_reduction_buff 未明確核准執行 |
| technique | MAR-008 | 崩山肘 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | PSM-001 | 棍擊 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | PSM-002 | 架棍格擋 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | PSM-003 | 橫掃棍 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | PSM-004 | 連環棍打 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | PSM-005 | 崩岳重棍 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | PSM-006 | 震地棍 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | SP-001 | 直刺 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | SP-002 | 架槍 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | SP-003 | 挑擊 | needs_specification | false | 2 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| technique | SP-004 | 穿陣突刺 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | SP-005 | 掃腿槍 | needs_specification | false | 2 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true |
| technique | SP-006 | 封鎖戰線 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | SP-007 | 雷鳴貫穿 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | SWR-001 | 斜斬 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | SWR-002 | 格擋反擊 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | SWR-003 | 突刺 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | SWR-004 | 破勢斬 | needs_specification | false | 10 | 仍有未解決規格欄位；mechanics.execution_allowed 尚未明確設為 true；效果元件 defense_break 未明確核准執行 |
| technique | SWR-005 | 連環劍擊 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | SWR-006 | 旋身斬 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
| technique | SWR-007 | 流光斷空 | needs_specification | 未設定 | 2 | missing_fields 必須明確提供空陣列；mechanics.execution_allowed 尚未明確設為 true |
