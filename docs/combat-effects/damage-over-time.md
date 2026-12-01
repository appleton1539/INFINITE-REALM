# 持續傷害與週期觸發

每個 DOT／區域傷害實例必須記錄 source_id、target、damage_type、amount 或 damage_formula、remaining_rounds、next_tick_round、tick_limit_per_target、stack_key、來源施法紀錄及中斷條件。

- 預設在目標回合開始或指定 tick 時點觸發；每個效果必須明確指定，禁止 AI 自行選擇。
- 同一效果對同一目標每回合最多觸發次數由規格指定；未指定則不執行。
- 每回合重新擲骰或固定傷害必須明確標示；不能由 AI 推斷。
- 疊加政策必須是 stack、refresh、replace 或 reject 其中之一。
- 每次 tick 都走共用傷害核心並建立獨立紀錄；不能在一個回合推進請求中重複扣血。
- 施法者失去專注、目標離開區域、進入遮蔽、滅火或效果被解除等條件，必須逐項記錄。
