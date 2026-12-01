# R66 星界神話卡池（總圖鑑 200 張）、先鋒轉生、公會協作討伐與全流程大優化（`0.95.0-content-r66`）

## 一、全新內容擴充
1. **星界神話卡池（+40 張新卡，全卡池總圖鑑 160 → 200 張）**
   - `scripts/services/celestial_gacha_catalog.gd`：新增 4 位星界 SSR 覺醒隨從、4 個星界 SSR/SR 秘傳技能、4 件星界 SSR/SR 傳說神裝與 28 件星界收藏小物，享 **SSR 10% UP＋10 抽必中 SSR 保底**，並新增 180 / 200 張終極圖鑑里程碑。
2. **先鋒轉生・武器覺醒系統（Lv.0 → Lv.10）**
   - `scripts/services/ascension_catalog.gd`：消耗殘響與鍛造核心永久提升全隊傷害、生命與爆擊（完整納入現有數值軟上限），解鎖 10 階先鋒稱號並於每次轉生贈送免費抽卡券與冒險經驗。
3. **公會協作討伐（3 階段寶箱）**
   - `scripts/services/guild_raid_catalog.gd`：整合於「榮譽補給」，依戰隊戰力發動公會支援出擊，累計傷害達 3,000 / 9,000 / 20,000 解鎖 3 階段公會寶箱（大量殘響、抽卡券與鍛造核心）。

## 二、全遊戲流程大優化
1. **智慧紅點＋一鍵全領（Smart Red-Dot & Claim All）**：前哨村莊 4 大據點按鈕即時顯示待辦／可領紅點數，頂部新增「一鍵全領」一次領齊每日簽到、任務、懸賞、200 張圖鑑里程碑、賽季、排行榜與公會階段寶箱。
2. **一鍵最強配裝（Auto-Equip Best Loadout）**：自動掃描 200 張圖鑑，依稀有度與星級瞬間裝備最強 2 隨從＋2 技能＋3 神裝＋3 聖物。
3. **全生命週期村長導引**：`village_progression_catalog.gd` 串聯新手百抽 → 一鍵配裝 → 遠征 → 地宮/詞條突襲 → 世界王 → 公會討伐 → 先鋒轉生。

## 驗證
- `content_r66_flow_expansion_test.gd`（PASS）
- `content_r56`～`content_r65`＋`content_r52_seal` 回歸測試全數 PASS
- `tools/build_font_subset.py` PASS（低於 1.55 MB 上限）
