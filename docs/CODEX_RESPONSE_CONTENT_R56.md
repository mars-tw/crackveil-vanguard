# Crackveil Vanguard — R56 內容擴充總結 (`0.85.0-content-r56`)

## 新增四大核心玩法系統

1. **裂隙地宮（Dungeon Mode）**
   - 服務模組：`scripts/services/dungeon_catalog.gd`
   - 三層連戰推進：`前廳試煉`（第 1 層，45 擊殺）→ `寶庫守衛`（第 2 層，75 擊殺）→ `深層王座`（第 3 層，110 擊殺）。
   - 每通關一層即時結算殘響與裂隙契約券、回復全隊 25 HP 並自動獲得「地宮賜福」增益，推進至下一層；通關第 3 層觸發完整勝場結算並紀錄最高層數與通關次數。
   - HUD 頂部與行動計時欄同步顯示地宮層數與剩餘擊殺目標。

2. **獎勵關卡：星輝金庫（Bonus Stage）**
   - 服務模組：`scripts/services/bonus_stage_catalog.gd`
   - 60 秒限時高掉寶秘境，全隊移速 +15%，時間到自動結算勝場，依擊殺數計算高額殘響獎勵（基礎 90 + 擊殺加碼最高 +120）並必得 1 張「裂隙契約券」。

3. **刷寶懸賞任務（Loot-grinding Bounties）**
   - 服務模組：`scripts/services/bounty_catalog.gd`
   - 6 項可追蹤刷寶懸賞（累計擊殺、擊殺精英、地宮通關層數、金庫通關、封印裂隙、裂隙祈願），支援一鍵領取殘響與契約券、以及手動刷新進入下一輪懸賞。

4. **裂隙祈願抽卡系統（100% 免費局內貨幣）**
   - 服務模組：`scripts/services/gacha_catalog.gd`
   - **完全合規設計**：零真實金流、零付費內購，所有抽卡僅消耗局內免費貨幣（`裂隙契約券` 1 張／抽，新存檔贈 3 張；或 `殘響` 60 單抽／540 十連）。
   - **機率公示與保底**：SSR 2%｜SR 10%｜R 28%｜N 60%，10 抽保底 SR 以上、30 抽保底 SSR，UI 即時顯示保底倒數。
   - **16 件聖物收藏與裝備**：重複聖物自動升星（Lv.1–Lv.5）並返還殘響；最多同時裝備 3 件聖物，實質加成全隊傷害、最大生命、拾取範圍、爆擊率、移速、封印速度與殘響獲取率。

## 主選單與整合介面

- `scripts/ui/realm_hub_board.gd`：四分頁響應式大廳（`地宮`｜`金庫`｜`懸賞`｜`祈願`），掛載於主選單 `SidePanel`。
- `scripts/ui/main_menu.gd`：主選單底部新增「地宮祈願」入口（與「設定」並列，維持 320×568 / 390×844 直式零溢位）。
- `scripts/autoload/meta_progress.gd`：新增 `[r56]` 持久化區段與聖物／地宮／金庫／懸賞／抽卡完整 API。
- `scripts/autoload/game_manager.gd` & `scripts/ui/hud.gd`：整合地宮連戰推進、金庫 60 秒限時結算、懸賞事件寫入與 HUD 專場橫幅。

## 驗證結果

- `python -X utf8 tools/build_font_subset.py`：PASS（1,540,196 bytes，新增繁中字形完整收錄）
- `check_sprite_luminance.py` / `check_r37_release_assets.py` / `check_r38_content_assets.py` / `check_r44_runtime_assets.py`：全數 PASS
- `test_r32_loading_recovery.mjs` / `test_r36_webgl_state_cache.cjs` / `test_r41_mobile_startup.cjs`：全數 PASS
- `R14RegressionTest`（8 種視口達標）/ `R29MenuModalTest` / `R39MobileHUDTest` / `R44StoreTest` / `ContentR1NavigationTest` / `ContentR4Test`（33,397 checks）：全數 PASS
- `content_r51_text_test.gd` / `content_r52_layout_test.gd` / `content_r53_layout_test.gd` / `content_r54_polish_test.gd`（35 checks）/ `content_r55_polish_test.gd`（32 checks）/ `content_r56_modes_test.gd`（28 checks）：全數 PASS，0 `SCRIPT ERROR`
