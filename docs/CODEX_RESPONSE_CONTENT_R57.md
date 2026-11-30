# Crackveil Vanguard — R57 內容擴充總結 (`0.86.0-content-r57`)

## 新增四大深度玩法系統

1. **每日七日簽到里程碑（Daily Check-in）**
   - 服務模組：`scripts/services/daily_checkin_catalog.gd`
   - 7 日循環簽到獎勵（第 1 日啟程補給至第 7 日「七日大賞」+260 殘響、+3 張契約券、+5 顆鍛造核心），依本地日期防止同日重複領取並持久紀錄累計天數與連續進度。

2. **世界王討伐戰（World Boss Raid）**
   - 服務模組：`scripts/services/world_boss_catalog.gd`
   - 3 隻世界王可隨時挑戰：`深淵蝕龍・卡爾薩斯`、`熔核巨像・布蘭德`、`虛空星王・奧瑞恩`。
   - 限時 90 秒輸出討伐戰，時間到自動結算並依擊殺與精英數給予 `C / B / A / S` 評級，發放高額殘響、契約券（S 級 +2 張）與「鍛造核心」，同步紀錄各王最高評級與分數，HUD 即時顯示討伐倒數與分數。

3. **聖物精煉與隨機詞條系統（Relic Reforge）**
   - 服務模組：`scripts/services/relic_reforge_catalog.gd`
   - 已獲得的聖物可消耗 1 顆「鍛造核心」或 35 殘響進行精煉，隨機洗出 `普通 / 精良 / 史詩 / 傳說` 四階詞條（鋒刃傷害、堅壁生命、疾風移速、會心爆擊、磁場拾取、聚財殘響）。
   - 裝備中的聖物詞條直接疊加至實戰全隊屬性，並納入刷寶懸賞進度。

4. **英雄突破系統（Hero Breakthrough）**
   - 服務模組：`scripts/services/hero_breakthrough_catalog.gd`
   - 消耗殘響與鍛造核心進行 5 階突破（`初醒先鋒` → `淬鋒守望` → `破界戰將` → `星輝統領` → `裂隙主宰`），最高永久提供全隊傷害 +30%、最大生命 +40%、爆擊率 +10%、移速 +10%。

## 大廳與刷寶循環升級

- `scripts/ui/realm_hub_board.gd`：升級為 2×3 六分頁響應式大廳（`地宮`｜`金庫`｜`世界王`｜`懸賞`｜`祈願精煉`｜`簽到突破`），320×568 / 844×390 / 1366×600 全視口零溢位。
- `scripts/services/bounty_catalog.gd`：懸賞任務擴充至 8 項（新增「世界王討伐」與「聖物精煉師」）。
- 100% 免費局內貨幣，零付費內購，符合 App Store 與 Google Play 規範。

## 驗證結果

- `build_font_subset.py`：PASS（1,542,108 bytes）
- `content_r57_systems_test.gd`：PASS（36/36 checks）
- `content_r56_modes_test.gd`：PASS（28/28 checks）
- `content_r52_seal_test.gd`：PASS（98/98 checks，無禁用舊術語）
- `content_r54_polish_test.gd`（35 checks）/ `content_r55_polish_test.gd`（32 checks）
- `R14RegressionTest` / `R29MenuModalTest` / `R39MobileHUDTest` / `R44StoreTest` / `ContentR4Test` + 全資產與 Web 測試：全數 PASS，0 `SCRIPT ERROR`
