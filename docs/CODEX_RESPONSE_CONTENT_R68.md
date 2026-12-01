# R68 iPhone 16 手機排版、直橫翻轉、觸控捲動、登入頁與局內一鍵切換大修（`0.97.0-content-r68`）

## 修復重點
1. **解除 iOS 無法上下翻轉限制**
   - `project.godot` 設定 `window/handheld/orientation=4`（Sensor 全方向自動旋轉，支援直向、橫向與上下翻轉）。
2. **iPhone 16 動態島／底部安全區防跑版**
   - `scripts/services/mobile_tuning.gd` 新增 `safe_insets()`，即時讀取 `DisplayServer.get_display_safe_area()` 並換算至 UI 座標，確保登入頁、前哨村莊與局內 HUD 皆避開動態島與 Home 條。
   - `scripts/ui/main_menu.gd` 手機版 `SidePanel` 改為全安全區模態抽屜（橫向不再被擠在角落），捲動區啟用 `scroll_deadzone = 12`。
3. **修復任務無法點選、廣告按鈕按不到（iOS 觸控捲動與分頁重設計）**
   - `scripts/ui/realm_hub_board.gd` 全卡片／容器改為 `MOUSE_FILTER_PASS`、文字／圖片改為 `MOUSE_FILTER_IGNORE`，解決 iOS 觸控拖曳被卡片吃掉無法往下滑動的問題；所有按鈕高度保證 `>= 42–46px`。
   - 「村長佈告」拆為 **任務懸賞｜深淵遠征** 兩顆子分頁（預設直接顯示任務與簽到）；「榮譽補給」拆為 **百倍廣告｜公會排行｜賽季軌跡** 三顆子分頁（預設直接將 **百倍激勵廣告按鈕** 置頂顯示，免往下滑動即可一鍵點擊）。
4. **遊玩中一鍵切換全功能（局內整合）**
   - `scripts/ui/hud.gd` 戰場右上角新增 **「村莊」** 快捷鈕（附帶即時紅點計數，如 `村莊(3)`），戰鬥中一鍵直接開啟村莊抽屜；並修復 `PauseTabs` 原除以 3 導致第 4 頁（村莊）在手機直向溢出畫面的錯誤，同時壓縮橫向頂欄高度讓 iPhone 16 橫向仍擁有充足捲動空間。
5. **修復人物移動抽蓄與移除戰場奇怪定位點／線組**
   - `scripts/heroes/follower_controller.gd`：新增比例式減速到點阻尼，消除隨從在陣型定位點周圍高速來回震盪抽蓄。
   - `scripts/heroes/hero.gd` & `scripts/player/player_visual.gd`：新增搖桿微噪死區（0.12）、平順加速度阻尼、移動時不讓斬擊微步搶奪速度，並將左右翻面死區放寬至 `0.24` 消除上下走動時的左右鬼畜翻轉。
   - `scripts/heroes/formation_ground_template.gd` & `scripts/heroes/squad_manager.gd`：隱藏地面色帶／箭頭／虛線框與腳下黑白定位點（`_draw_foot_markers`），還原乾淨爽快的戰鬥畫面。

## 驗證
- `content_r68_iphone16_mobile_test.gd`（iPhone 16 393×852 直向＋852×393 橫向全數 PASS）
- `content_r52_seal` ＋ `content_r56`～`content_r67` 回歸測試全數 PASS
- `tools/build_font_subset.py` PASS（`1,549,060 bytes`，零成長）
