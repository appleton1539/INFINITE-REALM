# 召喚物與持續存在物

召喚物必須建立獨立 combat entity 或可被戰鬥系統識別的召喚物紀錄，欄位至少包括 owner_character_id、source_spell_id、HP/max_HP、position、side、duration、action_profile、command_limit、death_cleanup。

- 召喚物不是施法者角色的複製品；只具備來源規格列出的能力。
- 召喚物回合行動、攻擊、移動、受傷、死亡及召回必須有正式紀錄。
- 控制數量上限按施法者統計，施法前先驗證。
- 屍體、物品或其他材料成本必須鎖定並消耗一次，不能由文字描述略過。
- 持續時間到期、HP 歸零或施法者死亡時如何處理，逐法術定義。
- AI 不得創造未列出的召喚物技能、智慧或特殊抗性。
