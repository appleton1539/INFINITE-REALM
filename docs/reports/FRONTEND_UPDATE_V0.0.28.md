# INFINITE REALM V0.0.28 更新摘要

## 副本房間成員與審核

- 將副本報名審核移入「我的副本房間」，並於名單區分已加入成員與待審報名。
- 名額數只計已加入成員；待審報名以半透明列顯示，GM 可核准或拒絕。
- GM 與玩家可點選可見成員查看安全範圍內的角色資料；GM 可移除已加入玩家。
- 新增資料庫 migration：`20261219192300_instance_room_roster_details_and_removal.sql`。

## 部署提醒

- 請先套用新的 Supabase migration，再使用房間名單、審核及移除功能。
- 過往必要的副本房間 migration 仍須按時間順序套用。

## 版本

- 集中版本檔 `version.json` 更新為 `0.0.28`。
