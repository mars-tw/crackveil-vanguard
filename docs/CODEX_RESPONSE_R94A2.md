# CODEX_RESPONSE_R94A2：實機體驗優化 A2 線（畫面辨識、手感、血量）

- 分支 `cv-r94a2`，起點 `8caa085`（內容版本 `1.1.2-content-r93.5`，本線不改版本號）。
- 計畫：`docs/OPTIM_PLAN_R94A2.md`。證據：`docs/evidence/r94a2/`。
- 新增：`scripts/shaders/enemy_readability.gdshader`、`scripts/services/haptics.gd`、七支測試 `scripts/debug/content_r94a2_*_test.gd`。
- 改的檔（本線擁有）：`enemy.gd`、`r4_battle_identity.gd`、`hero.gd`、`ad_watch_overlay.gd`、`summon_shop_screen.gd`、`player_settings.gd`、`tools/check_sprite_luminance.py`。`player_visual.gd`、`mobile_tuning.gd` 沒有改。
- 動到別人檔案的地方另列在最後一段。

## 每項做了什麼

### P1 敵我分得清
問題：遊戲實際畫的是 `r35`／`r38` 圖集，舊的亮度工具只量沒在用的舊圖集。實際量下來，敵人 13 種有 11 種在某個關卡色調下沒過亮度＋飽和度雙閘門，例如 `enemy_grunt` 平均亮度 0.261、`enemy_elite_split` 0.198、`enemy_tank` 飽和度 0.141。第 1 關的藍色關卡色調又把敵人往地板的藍灰拉。隊員的我方標示只有 1.2 寬的淡青半弧。
怎麼修：
- 新著色器 `enemy_readability.gdshader`（沿用 `hero_silhouette.gdshader` 的鄰點外框做法）：
  - 紅橘外框：至少 2.5 texel、至少 2.5 個螢幕像素，最多 4 texel。縮得很小的敵人會自動多取幾個 texel。
  - 外框只取同一格（128 texel）裡的像素，不會畫出隔壁幀的假外框。
  - 灰甲、黑布這類低飽和部位往暖色偏 40%；亮度曲線 `L^0.8` 把暗部提亮，色相不變。
  - 關卡色調、受擊白閃、死亡淡出、Boss 透視都照舊。
- `enemy.gd`：所有敵人的逐幀動畫節點共用同一個 static `ShaderMaterial`。物件池重生不重建、不重編譯，同一張圖集仍能合批。外框跟著每一幀的剪影走，沒有整張圖位移或縮放。
- 隊員：`r4_battle_identity.gd` 在每位活著的隊員腳下畫青色橢圓圈（半徑 24、壓扁 0.4、3px 加深色描邊）。隊長的金圈、皇冠、金邊照舊。
- `check_sprite_luminance.py --runtime`：讀角色索引量 `r35`／`r38` 圖集。敵人照戰鬥實際上色量（著色器參數直接從著色器檔讀），乘上白色與十個關卡色調、外框最細與最粗各一次，共 286 種組合全部要過。英雄只列結果、不擋。CI 的亮度步驟加了這一行。

測試與結果：
- `content_r94a2_readability_test`：新寫法 40 項全過；舊寫法 40 項中 25 項失敗（沒有材質、沒有外框參數、沒有青圈）。
- 換算到畫面上最細的外框是 `enemy_bloom_wisp`：手機直拿 0.83、橫拿 0.83、iPad 1.25 CSS px。一般小兵手機 1.19、iPad 2.28 CSS px。
- `check_sprite_luminance.py --runtime`：新寫法 286 種組合全過，最小餘裕 0.0215（`enemy_elite_split`，ember 關）；舊寫法 13 種敵人有 11 種失敗，共 111 種組合不過。
- 網頁版同一關、同一時間點的截圖量外框顏色像素（`screen_pixel_counts.json`）：手機直拿 75 → 2,306、橫拿 198 → 2,441、iPad 直拿 79 → 11,430。
- 截圖：`phone_battle_390x844_before_after.jpg`、`landscape_battle_844x390_before_after.jpg`、`ipad_portrait_1024x1366_before_after.jpg`、`ipad_landscape_1366x1024_before_after.jpg`（左舊右新）。

### P1 iPad 鏡頭拉近
問題：平板倍率固定 1.12。iPad 直拿時遊戲畫面寬 1280 單位只對到 1024 CSS px，主角很小，而且直拿、橫拿大小不一樣。
怎麼修：`hero.gd` 平板改成短邊固定看到 800 個世界單位，最低 1.12。iPad 直拿 1.12 → 1.60，橫拿 1.12 → 1.20；手機（2.2／1.22）、桌機（1.0）、1280×720 平板（1.12）都不變。
測試 `content_r94a2_camera_test`：
- 新寫法 16 項全過；舊寫法 6 項失敗。
- 隊長實際身高：iPad 直拿 115 → 165 CSS px，橫拿 154 → 165 CSS px，兩個方向一樣大。iPad mini 直拿 120、安卓平板 129 CSS px。

### 保留等級，血量跟著長（使用者決定）
公式（隊長與隊員同一條）：等級加成 = min(45%, 1.5% × (等級 − 1))，以角色原始 HP 計，再乘局外倍率。
- 全新存檔的隊長：Lv.1 113、Lv.10 129、Lv.24 152、Lv.31 以上 164（封頂）。原本 Lv.24 開局仍是 113。
- 局內升級補同一條公式的差額：上限和目前 HP 都加這個量。「Lv.5 開局升到 Lv.10」和「Lv.10 開局」的上限完全一樣。
- 寫在 `hero.gd`，沒改 `meta_progress.gd`，所以不會和 C 線改的 `get_relic_bonuses()` 撞在同一處。差額乘上當下的局外倍率，C 線的金幣強化生命會一起乘進來。
- 疊起來的上限（難度要一起算，計畫裡有表）：
  - 最大 HP = 原始 HP ×（1 ＋ 等級加成，最多 45%）× 局外倍率（天賦活力最多 +10%、天賦樹與 C 線金幣強化生命最多 +30%，程式原本就封頂 ×4.0）＋ 裝備 ＋ 局內「裂隙護甲」（+20，最多 5 張）。
  - 常見上緣：Lv.31、局外 ×1.43、5 張護甲，約 328。一般玩家開局在 114～230。
  - C 線金幣強化另有攻擊最多 +20%。最終頭目建議照這個上緣調。
- 測試 `content_r94a2_level_hp_test`：新寫法 71 項全過；舊寫法 21 項失敗。

### C 線轉來：「繼續上次戰鬥」血量被重設
- 原因：暫停時的存檔有記目前 HP 和上限，但繼續時只還原目前 HP，還被重設後的上限（只剩原始 HP）夾住。所以 168/175 會變 115/115。
- 怎麼修：
  - `hero.gd` 新增 `restore_run_hp()`：先把等級血量對齊存檔的等級。
  - 上限取「存檔當時的上限」和「現在照等級、局外加成算出的上限」中較大的一個，再還原目前 HP。
  - `game_manager.gd` 還原血量那一處改成呼叫它（見最後一段）。
- 測試 `content_r94a2_resume_hp_test`：
  - 走正式流程：Lv.16 開局 → 上限 +40 並受傷 → 按暫停存檔 → `resume_saved_run()`。
  - 新寫法 17 項全過：還原成 171.8/178.8，十個物理格後也沒有重複加；舊存檔沒有記上限時，給 Lv.16 的上限 138.8。
  - 舊寫法 5 項失敗：146.3/153.3 → 113.3/113.3，和 C 線看到的一樣。

### P2 廣告領獎鍵跳動
- 原因：倒數結束時把「放棄獎勵」藏起來，面板矮了 52px，重新置中後領獎鍵往下跳 27px。
- 怎麼修：「放棄獎勵」改成透明、停用、點不到，但保留原本的位置。狀態列固定高度、不撐寬，字太長就縮小，最小 12px。
- 測試 `content_r94a2_ad_claim_test`：4 種尺寸，新寫法 48 項全過；舊寫法 8 項失敗，四種尺寸都往下移 27px。
- 網頁版截圖：舊版倒數中領獎鍵頂端在 922（2 倍像素），完成後 976；新版前後都在 922。見 `phone_ad_claim_390x844_before_after.jpg`，四格依序是舊倒數、舊完成、新倒數、新完成，紅線是倒數中的位置。

### P2 召喚選卡說明被切（橫拿）
- 怎麼修（`summon_shop_screen.gd`）：畫面高度 <450 時，「返回戰場」移到標題列右側（132×44）。
- 卡片改用較緊的排法：內距 12→8、行距 8→4、卡名 18→16、說明 13→12，面板上下留白 10→6。
- 直拿與大螢幕照舊。
- 測試 `content_r94a2_summon_cards_test`：
  - 用實際戰鬥裡說明最長的候選。
  - 新寫法 60 項全過，涵蓋 844×390、915×412、667×375、844×390 加 iPhone 安全區、390×844、1280×720。
  - 舊寫法：卡片超出卡片區 4／9／72／72px，橫拿全部失敗。
- 截圖：`landscape_summon_cards_844x390_before_after.jpg`。舊版那次隨機抽到的說明比較短，沒有切到；切到的情形見體驗報告橫 022 和測試數字。

### B 線轉來：局內抽到寵物要有揭曉演出（手 026）
- 實際流程是 `draw_committed` 送來結果（`purchase_summon("pet")` 不經 `show_result`），兩處都接上 B 線的 `gacha_reveal_overlay.gd`。
- 帶 `pet_id`，播寵物自己的待機幀；同一次抽取只播一次。
- 測試在 `content_r94a2_summon_cards_test` 裡，用金幣實際抽寵物：揭曉出現、是抽到的那隻、播牠自己的幀、同一次抽取不重播。舊寫法失敗。
- 截圖：`phone_summon_pet_reveal_after_390x844.jpg`（新）、`landscape_summon_pet_before_844x390.jpg`（舊版只有一行小字）。

### 實機手感：觸覺回饋
- `scripts/services/haptics.gd`（`class_name Haptics`）：
  - `Haptics.pulse(kind)` 只在手機原生版震動（`OS.has_feature("android") or OS.has_feature("ios")`，而且不是 web），呼叫 `Input.vibrate_handheld`。
  - 長度：升級卡 18ms、封隙 40ms、復活 60ms、隊長倒下 120ms。
  - 測試用替身攔截呼叫。
- 時機：選到升級卡（`level_up_screen.gd`）、隊長倒下、看廣告復活（`hero.gd`）。封隙完成要由 A1 在 `formation_relay.gd` 呼叫 `Haptics.pulse("seal")`，見下面「待接」。
- 開關：
  - `player_settings.gd` 新增 `haptics_enabled`，預設開、會存檔。
  - 暫停設定和主選單設定各一個「手機震動」，兩邊同步。
  - 兩個開關都放在設定頁最後一列：放進原本的勾選格，會把「高對比」「介面大小」擠出手機第一屏，R14 的可達性檢查會失敗。
- 安卓兩個匯出設定加 `permissions/vibrate=true`。
- 測試 `content_r94a2_haptics_test`：新寫法 27 項全過；舊寫法 20 項中 14 項失敗。
- 截圖：`phone_menu_haptics_toggle_after_390x844.jpg`。

## 完整回歸
- 照 CI 跑（`deploy-web.yml` 的 regression 清單），先清空使用者資料夾、LF 換行：**178 支全過**（B 線 171 支＋本線 7 支），耗時 1,458 秒。CI 的兩個亮度步驟（舊圖集、`--runtime`）與 `check_ui_glyphs` 也都通過。
- 跑第一次時有兩支失敗，都已修正：
  - `R14RegressionTest`：新開關擠出第一屏 → 改放設定頁最後。
  - `ReviewR36RootTest`：舊測試寫死平板倍率 1.12 → 見最後一段。
- 網頁版匯出（`web_check.sh`）：export／finalize／packaged assets／mobile startup 都通過。
- 字型：新字都在子集裡，子集沒重建，大小不變（1,549,880 位元組）；`check_ui_glyphs` 缺字 0。

## 沒做到的項目與缺件
- **英雄圖集也沒過雙閘門**：`--runtime` 量出 13 位英雄有 9 位沒過，分別是 captain、rift_sniper、arc_scout、line_mender、orbit_guard、pulse_artificer、shepherd、tide_oracle、shadow_ronin，多半是飽和度不足。英雄不是這次的範圍，要用 `gpt-image-2` 重畫圖集才修得好，所以只列出、不擋 CI。
- **封隙完成的震動還沒接上**：`formation_relay.gd` 是 A1 的檔，本線沒改。合併後在封隙完成處加一行 `Haptics.pulse("seal")` 即可；測試發現該檔已有呼叫時會自動檢查。
- **實機震動沒在真手機上試**：無頭與網頁版都不會震，本線用替身驗證呼叫。真機要在安卓／iOS 原生版確認手感與權限。

## 動到別人檔案的地方
- `scripts/ui/hud.gd`（A1）兩段：
  - `_build_pause_settings_page()` 最後加「手機震動」勾選框（`PauseHapticsCheck`）。
  - `_sync_settings_controls()` 開頭加三行同步。
- `scripts/ui/main_menu.gd`（C）兩段：
  - `_build_settings_panel()` 在「介面大小」滑桿後加「手機震動」勾選框（`MenuHapticsCheck`，用 meta 找，不加成員變數）。
  - `_sync_settings_controls()` 開頭加同步迴圈。
- `scripts/ui/level_up_screen.gd`（A1）一行：`_on_upgrade_pressed()` 第一行呼叫 `Haptics.pulse("upgrade")`。
- `export_presets.cfg`：兩個安卓設定各加一行 `permissions/vibrate=true`，沒動版本號。
- `scripts/autoload/game_manager.gd`（A1）一段：`start_run()` 還原存檔血量那處，改成呼叫 `player.restore_run_hp(snap_hp, snap.max_hp)`；沒有這個方法時走原本的寫法。
- `scripts/debug/review_r36_root_test.gd`（既有測試）：`TABLET_ZOOM` 原本寫死 1.12。改成照新規則算出該視窗的倍率，`max(1.12, 短邊 / 800)`，仍是精確比對。這是使用者要求的 iPad 鏡頭變更，不是放寬。
- `.github/workflows/deploy-web.yml`：
  - 亮度步驟加 `check_sprite_luminance.py --runtime`。
  - regression 清單最後加 7 支新測試。
