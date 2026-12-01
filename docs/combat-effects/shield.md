# 護盾與傷害吸收

護盾是有容量、持續時間、來源及互斥規則的效果，不是無條件免疫。

必備欄位：capacity_initial、capacity_remaining、damage_types_covered、duration_rounds、stack_policy、break_on_zero、remove_on_expire、counterable_by、source_spell_id。

- 目前共用傷害核心順序是裝備護甲減免 → 額外減免 → 護盾吸收 → HP。
- 每個護盾按建立時間及 ID 的固定順序吸收，避免不同客戶端結果不一致。
- 同名護盾是否覆蓋、刷新或拒絕重複施放，必須由個別法術指定。
- 寒冰屏障等限制施法／移動的副作用必須另建控制標籤，不能只建立 shield 效果。
- 護盾吸收量公式與最大吸收上限若同時存在，應採較低者；如來源規則另有明文，需由 GM 核准。
- 護盾不得自動吸收控制、詛咒或精神效果，除非規格明確列出。
