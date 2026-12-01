# 地形、區域與環境效果

區域效果需記錄 shape、radius／length／width／height、center_position、duration、terrain_tags、target_filter、tick_policy、line_of_sight、cover_interaction、destruction_hp。

- 每回合以伺服器地圖位置計算哪些目標進入／離開區域。
- 同一目標同一區域每回合只觸發規格允許的次數。
- 牆、火牆、土牆、沙暴、風暴、冰面等要區分「地形物件」與「對角色套用的狀態」。
- 遮蔽、視線、飛行、接地、元素互動及物件耐久必須有獨立欄位。
- 未實作地圖碰撞／區域幾何判斷前，相關法術只能標記 GM 裁定，不可由 AI 宣稱已命中區域內所有人。
