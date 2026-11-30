# Crackveil Vanguard — R58 內容與美術素材擴充總結 (`0.87.0-content-r58`)

## 新增 8 件全新遊戲美術素材 (`assets/art/r58/`)

- **4 張 640×180 高對比 WebP 專場橫幅插畫**：
  - `assets/art/r58/banner_dungeon.webp`（裂隙地宮三層寶庫）
  - `assets/art/r58/banner_world_boss.webp`（世界王討伐戰：深淵蝕龍）
  - `assets/art/r58/banner_gacha.webp`（裂隙祈願聖物祭壇）
  - `assets/art/r58/banner_tower.webp`（無盡裂隙高塔）
- **4 枚高辨識度 SVG 專場徽章**：
  - `emblem_tower.svg`、`emblem_boss.svg`、`emblem_gacha.svg`、`emblem_season.svg`
- 全部直接掛載至 `scripts/ui/realm_hub_board.gd` 各大廳專場卡片頂部，顯著提升視覺層次與質感。

## 新增四大玩法系統

1. **無盡裂隙高塔（Spire Tower：1F → 30F）** — `scripts/services/spire_tower_catalog.gd`
   - 30 層遞進爬塔天梯，每 5 層（5F / 10F / 15F / 20F / 25F / 30F）設里程碑頭目樓層，通關發放高額殘響、契約券、鍛造核心與 +60 賽季經驗；戰鬥 HUD 即時顯示高塔樓層與剩餘擊殺目標。
2. **聖物套裝共鳴系統（Relic Set Resonance）** — `scripts/services/relic_set_catalog.gd`
   - 16 件聖物劃分為 4 大套裝（`星輝套裝`、`熾焰套裝`、`虛空套裝`、`守護套裝`），裝備 2 件或 3 件同套裝即時啟動強大套裝共鳴（傷害 / 生命 / 爆擊 / 移速 / 封隙加速 / 殘響加成）。
3. **先鋒外觀塗裝系統（Vanguard Skins）** — `scripts/services/skin_catalog.gd`
   - 4 款可解鎖塗裝光環（`原初藍焰`、`極光聖銀`、`熔核赤金`、`星海紫宸`），以免費殘響解鎖並自由切換。
4. **免費賽季挑戰通行證（Season Trial Track）** — `scripts/services/season_trial_catalog.gd`
   - 100% 免費遊玩累積賽季經驗（地宮／高塔／世界王／金庫自動累分），共 5 階免費獎勵軌（最高 1000 XP 領取 +320 殘響、+3 張契約券、+5 顆鍛造核心）。

## 驗證結果

- `build_font_subset.py`：PASS（1,544,844 bytes）
- `content_r58_assets_systems_test.gd`（28/28 PASS，含 8 件新素材實載驗證）
- `content_r57_systems_test.gd`（36/36）、`content_r56_modes_test.gd`（28/28）、`content_r52_seal_test.gd`（98/98）
- `content_r54_polish_test.gd`（35）、`content_r55_polish_test.gd`（32）、`R14` / `R29` / `R39` / `R44` / `ContentR4` + 全資產與 Web 測試：全數 PASS，0 `SCRIPT ERROR`
