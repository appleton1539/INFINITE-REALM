# INFINITE REALM V0.0.30 更新摘要

## 流程測試副本

- 沒有已核准正式角色的玩家，可在公開招募中的流程測試副本使用臨時測試角色報名。
- 臨時角色只屬於該流程測試副本；報名仍須 GM 審核。
- 非流程測試副本仍須使用已核准的正式角色；私人開發者測試副本的授權規則不變。
- 每位玩家或房主仍只能同時占用一個副本房間。

## 資料庫

- 新增 migration：`20261219204900_allow_flow_test_players_without_formal_characters.sql`。
- 請依序套用此 migration 及前置副本房間 migrations。

## 版本

- 集中版本檔 `version.json` 更新為 `0.0.30`。
