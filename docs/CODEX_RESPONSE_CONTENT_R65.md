# R65 深淵神話卡池（總圖鑑 160 張）、深淵遠征隊與每日詞條裂隙突襲（`0.94.0-content-r65`）

## 核心新增內容
1. **深淵神話卡池（+40 張新卡，全卡池總圖鑑 120 → 160 張）**
   - `scripts/services/abyss_gacha_catalog.gd`：新增 4 位深淵 SSR 覺醒隨從、4 個深淵 SSR/SR 秘傳技能、4 件深淵 SSR/SR 傳說神裝與 28 件深淵收藏小廢物（18 N + 10 R），獨立神話池享 **SSR 8% UP** 與 5/15 抽保底。
   - **全卡池圖鑑里程碑**：累積收集 15 / 35 / 60 / 90 / 120 / 150 張圖鑑即可領取大量星輝殘響與免費抽卡券。
2. **深淵遠征隊（村莊隨從派遣玩法）**
   - `scripts/services/abyss_expedition_catalog.gd`：新增 4 條深淵遠征路線（星礦護送隊、古塔偵查隊、裂隙清掃隊、深淵討伐隊），依抽卡圖鑑數、隨從星級與突破階級計算遠征戰力，最高觸發 **2.0× 大豐收倍率**，整合於前哨村莊「村長佈告」。
3. **每日詞條裂隙突襲（實戰新模式）**
   - `scripts/services/daily_rift_catalog.gd`：新增 4 種輪替戰場詞條突襲（狂暴疾風、星輝暴雨、極限爆擊、深淵過載），於 `game_manager.gd` 套用實戰火力與敵方血量/傷害倍率，首通享 **1.5× 殘響與加碼抽卡券**，整合於「傳送出擊」與局內暫停選單「村莊」分頁。

## 驗證
- `content_r65_abyss_expansion_test.gd`（24/24 PASS）
- `content_r56`～`content_r64`＋`content_r52_seal` 回歸測試全數 PASS
- `tools/build_font_subset.py` PASS（低於 1.55 MB 上限）
