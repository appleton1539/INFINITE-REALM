# 暫時性 NPC 戰鬥測試（2026-12-02）— 已清理

此文件為測試紀錄。測試已結束，所有測試專屬資料均已刪除。

## 已清理項目

- 遭遇戰 ID：`b9b08d74-3b7a-4b42-9394-4f2d5e59e6f7`
- NPC 凜刃 ID：`2206fe07-6cf4-4d1a-b001-0e646b66df0c`
- NPC 霜弦 ID：`39bc7e5a-b873-46f4-abf3-4844bec70f83`
- 專屬 entries ID：`217929a8-734e-4bc8-a3ce-28bbdc1d8d7e`、`5d1d4b7b-7e8b-4509-b795-28cace4fe98f`

資料庫清理採明確 ID + `is_npc=true` + `owner_id IS NULL` 條件，先刪除指定遭遇戰，再刪除兩名 NPC 與專屬 entries。資料庫回查確認上述遭遇戰、角色及 entries 的剩餘筆數均為 0。

## 保留項目

- 通用 NPC 支援欄位 `characters.is_npc` 與 ownerless NPC 支援。
- GM 管理 NPC 的戰鬥與法術施放功能。
- 一般玩家帳號每帳號一名正式角色的唯一限制。

未刪除任何正式玩家角色、帳號或其他戰鬥資料。
