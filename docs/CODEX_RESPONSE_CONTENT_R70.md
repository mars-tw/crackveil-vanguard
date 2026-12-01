# R70 戰鬥音效層次大升級、新菁英怪、怪物攻擊與全地圖 Boss 二階狂暴強化（`0.99.0-content-r70`）

## 升級重點
1. **遊戲音效與戰鬥打擊感強化（`scripts/autoload/audio_manager.gd`）**
   - 音效池由 12 軌擴充至 **18 軌**，避免大混戰時暴擊／升級／Boss 吼叫被雜兵擊中聲擠掉。
   - 新增動態隨機音高（`±6%～±10%`）與連擊遞增音高（`pickup`、`kill_thump` 隨連殺微幅上揚），消除連發音效的重複感。
   - 新增 4 組專屬合成戰鬥音效：`boss_volley`（Boss 彈幕能量鳴）、`boss_phase`（Boss 二階狂暴震盪）、`elite_cast`（菁英施法銳鳴）、`enemy_shot`（怪物遠程開火提示音）。
2. **新增 3 種全新菁英怪（菁英怪 6 → 9 種）與怪物遠程攻擊進化**
   - `scripts/services/special_elite_catalog.gd` & `scripts/enemies/enemy.gd`：
     - **虛空狙擊手 (`void_burst`)**：蓄力發射三連高速穿甲狙擊彈。
     - **震地巨獸 (`quake_slam`)**：重裝近身震擊＋四向雙層十字衝擊波。
     - **雷環織者 (`arc_spiral`)**：12 枚雙速交錯旋轉雷彈。
   - 普通遠程怪物開火附加 `enemy_shot` 聽覺提示，且 90 秒後進化為雙發夾角彈。
3. **全地圖 Boss 二階狂暴強化**
   - 所有 10 隻地圖 Boss 進入二階（<= 50% 血量）時觸發 `boss_phase` 狂暴震鳴＋鏡頭微震，且偶數波彈幕額外追加 **2 發高速瞄準追擊彈**；同步新增 `void_vortex`（虛空漩渦）與 `celestial_nova`（星界超新星）2 套高階 Boss 彈幕模式。

## 驗證
- `content_r70_audio_combat_boss_test.gd`（PASS）
- `content_r68`、`content_r67`、`content_r52_seal` 與 `tools/build_font_subset.py`（`1,549,060 bytes`）全數 PASS
