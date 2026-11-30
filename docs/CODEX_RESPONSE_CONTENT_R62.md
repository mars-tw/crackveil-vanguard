# Crackveil Vanguard — R62 卡池擴充、點陣圖示替換與終局數值平衡總結 (`0.91.0-content-r62`)

## 三大重點升級

1. **抽卡池大膨脹（36 張 → 120 張）** — `scripts/services/gacha_trash_catalog.gd` & `scripts/services/gacha_catalog.gd`
   - 新增 **84 件「裂隙小廢物／二手雜物」**（60 件 N 級趣味小廢物＋24 件 R 級二手戰備），全數併入 120 張總卡池；100 抽送出去充滿驚喜與長期收集感，不會第一天就全圖鑑畢業。
   - 小廢物不會自動擠佔核心聖物裝備欄，並在祈願頁新增「**小廢物圖鑑（已收集 X/84｜總圖鑑 Y/120）**」。

2. **全面移除大廳陽春 SVG 徽章，改用高品質 AI 點陣 WebP 圖示**
   - 新增 5 張 128×128 精緻點陣 WebP 圖示（`icon_dungeon.webp`、`icon_boss.webp`、`icon_gacha.webp`、`icon_tower.webp`、`icon_ad100x.webp`），全部掛載至 `scripts/ui/realm_hub_board.gd`，大廳不再使用簡易 SVG 徽章。

3. **角色能力軟上限與怪物難度平衡曲線** — `scripts/autoload/game_manager.gd`、`scripts/enemies/enemy.gd`、`scripts/autoload/meta_progress.gd`
   - **主線關卡（Campaign / Endless）**：維持 `HP ×1.0 / 傷害 ×1.0`，零影響既有平衡。
   - **星輝金庫（Bonus）**：`HP ×0.85 / 傷害 ×0.75`（爽刷割草）。
   - **裂隙地宮（1F → 3F）**：`HP ×1.25 → ×1.85 → ×2.60`、`傷害 ×1.10 → ×1.30 → ×1.55`。
   - **無盡裂隙高塔（1F → 30F）**：逐層遞增（`HP ×1.15 → ×5.99`，每 5 層里程碑額外 `×1.15`；`傷害 ×1.05 → ×2.21`）。
   - **世界王討伐戰（Tier 1 → 3）**：`HP ×2.0 → ×3.0 → ×4.2`、`傷害 ×1.30 → ×1.55 → ×1.80`。
   - **玩家終局軟上限**：傷害倍率上限 `5.5×`、最大生命倍率 `4.0×`、額外爆擊 `+75%`、移速倍率 `1.65×`，爽玩割草同時避免數值溢位或物理穿牆。

## 驗證結果

- `build_font_subset.py`：PASS（1,549,060 bytes，低於 1.55 MB 上限）
- `content_r62_pool_expansion_test.gd`（22/22 PASS，含 120 卡池、100 抽防畢業、終局怪物曲線、玩家軟上限與 5 枚點陣 WebP 圖示實載驗證）及 `R61`～`R52`、`R14`/`R29`/`R39`/`R44`/`ContentR4`：**全數 PASS，0 錯誤**。
