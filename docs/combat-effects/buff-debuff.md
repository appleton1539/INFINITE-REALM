# 增益、減益與屬性修正

每筆效果必須定義 stat_key、operation（add／multiply／override）、value、cap、duration、stack_policy、source_id、removal_conditions。

- 百分比加成先依該來源規格指定的基礎值計算，再按明定方式向下取整。
- 屬性不得突破角色規則上限；未定義上限時不得自行增加。
- 同名效果的疊加策略必須明確；預設採 reject，不允許 AI 假設可疊加。
- 臨時修正不可直接永久寫回角色基礎屬性。
- 速度、攻擊傷害、吟唱時間、MP 成本、抗性等不同統計必須分欄，不得用單一泛用 buff 文字替代。
- 冷卻與每回合使用次數要有獨立記錄，不能只靠效果剩餘回合數推算。
