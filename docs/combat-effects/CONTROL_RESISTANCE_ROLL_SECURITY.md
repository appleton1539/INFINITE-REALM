# 控制效果抵抗擲骰安全修正

## 目的

讓回合推進時的控制效果抵抗，與攻擊、反擊使用相同的伺服器端安全 D20 亂數來源。

## 修改

- 函式：`private.advance_combat_turn(uuid)`
- 原本：`floor(random()*20)::integer+1`
- 修正：`private.ir_secure_d20()`
- 保留本場 GM／管理員授權檢查。
- 保留回合循環、6 秒回合時間、死亡角色略過、效果 Tick 與控制抵抗流程。
- 不變更抵抗 DC、屬性修正、技能加值或控制效果持續時間規則。

## 驗證

已從資料庫重新讀取函式定義並確認：

- 使用 `private.ir_secure_d20()`：通過
- 不再呼叫 `random()`：通過
- GM 權限檢查仍存在：通過
- 一般效果 Tick 仍存在：通過
- 控制效果抵抗仍存在：通過

此修正只統一擲骰來源，不代表控制效果已完成完整遊戲端測試。


## Server-side dice enforcement update (2026-12-01)

The public RPC keeps the old `p_d20_roll` parameter so the current admin interface does not break, but the database implementation no longer uses that value. `private.resist_character_control` now generates the resistance D20 with `private.ir_secure_d20()` and returns the server-generated result. The role check also uses `coalesce(v_role,'')` so a missing profile cannot pass the GM/admin gate through SQL NULL semantics.

This removes trust in browser-side dice generation. The browser may still generate a value for compatibility, but it has no effect on the stored result.


## Legacy GM manual control-state path

The GM-only `private.create_character_effect` path was also updated. It keeps the existing UI contract but ignores and strips client-supplied `initial_roll`, rolls through `private.ir_secure_d20()`, validates the blocked-action list against the same server allowlist, and uses a NULL-safe GM/admin role check. This path is a manual GM adjudication tool; source-bound spell control effects should use `public.apply_combat_control_effect`.
