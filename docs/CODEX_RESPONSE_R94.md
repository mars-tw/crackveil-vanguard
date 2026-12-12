# CODEX_RESPONSE_R94：實機體驗優化 A1 線（戰鬥流程與新手引導）

- 分支 `cv-r94`，起點 `8caa085`（已含 B 線選單修改）。內容版本 `1.1.2-content-r94`（`project.godot`、`native/build-config.json`、`tools/finalize_r25_web_export.py`、`export_presets.cfg`、`README.md`）。
- 計畫：`docs/OPTIM_PLAN_R94.md`。截圖：`docs/evidence/r94/`（左／上是 `8caa085` 匯出的網頁版，右／下是本輪匯出的網頁版；同一套觸控驅動、全新瀏覽器存檔）。
- 新檔：`scripts/services/first_run_flags.gd`（新手引導旗標，自己的 `user://crackveil_first_run.cfg`，沒寫進 `meta_progress.gd`）、`scripts/services/stage_finale.gd`（時間上限、最終頭目、封隙獎勵、目標行），5 支測試 `scripts/debug/content_r94_*_test.gd`。

## 每一項

### 1. 第一次開遊戲的引導（P0）
- 第一次進戰鬥出 2 張情境提示卡（「怎麼操作 1/2」「怎麼過關 2/2」），不暫停、不擋操作；走動 100 單位或 7 秒自動換下一張，也可按「知道了」（≥44px）。卡片照 HUD 實際按鈕找空位（直拿在隊長下方或任務列下方、橫拿在下方兩群按鈕中間），不壓任何按鈕與資訊框。
- 完整教學（暫停→重看教學）從 6 頁減為 3 頁，白話寫「怎麼過關」「隊伍與升級」。
- 第一道封隙是帶領步驟（新存檔才有）：10 秒開，上方第一行「走到發光的圈裡，隊友會跟上」，地面一路箭頭、脈動金色光圈、人數牌改成「站上去 2 秒」；隊長站進光圈 2 秒就完成（陣形不限、不需隊友、沒有錯陣反噬），帶領期間敵人不會站進光圈。完成後記在 `first_run_flags.gd`，之後不再出現。
- 原本的陣形教學（`seal_lesson_seen`「楔形封得快回8血…」）改在帶領之後的下一道封隙出現；舊玩家（已過關或看過舊教學）直接當作完成。
- 測試 `content_r94_first_run_test`：舊寫法 43 項失敗 28 項；新寫法 212 項全過。

### 2. 封隙標記看得到（P0）
- 原因：遮蔽只算陣形／召喚等幾顆鈕，搖桿、衝刺、右側按鈕列都不算；邊距是 110 個畫面像素，手機 2 倍螢幕只剩 55；直拿 390 寬時箭頭的擺放範圍寬度是負的，箭頭根本畫不出來（截圖手 030、036）。
- 修法：看得到戰場的範圍改成「上方資訊列下緣～下方按鈕區上緣」；封隙不在範圍內、或被任何按鈕蓋住，就在範圍邊緣畫方向箭頭，箭頭下寫距離（40 單位＝1 公尺，畫面上至少 12px）。帶領步驟的箭頭徽章改用封隙圖示（楔形徽章像向上的箭頭）。
- 第一道封隙直拿時放在隊長上方（原本 +140 在右邊，壓到右側「補給」那排）。
- 測試 `content_r94_seal_marker_test`：舊寫法 105 項失敗 23 項；新寫法 169 項全過。截圖 `iphone_after_seal_under_controls_pointer.jpg`（封隙在下方按鈕區，箭頭與「11 公尺」在按鈕上方）。

### 3. 關卡時間上限＋最終頭目（使用者決定）
- 時間上限：第 1 關 480 秒（8 分），之後漸增，最多 600 秒（10 分）。只在主線關卡（不含地宮、世界王等特殊模式與無盡）。
- 時間到出「最終頭目・該關頭目名」：沿用該關頭目的圖、招式、兩輪攻防與半血第二階段；血量 ×3、傷害 ×1.2、體型 ×1.18。中頭目還在場時等它倒下再出。打倒最終頭目就過關，不需封隙。原本「三道封隙＋打倒頭目」提早過關保留。
- 封隙改加分：原本的回血＋金幣 30＋最終頭目血量 -15%（三道 -45%），提示寫「金幣 +30・最終頭目 -15%」。封隙完成時呼叫 A2 的 `Haptics.pulse("seal")`（`ResourceLoader.exists` 包起來）。
- 上方一行目標：「最終頭目 7:48 後出現・封隙 0/3（加獎勵）」；手機橫拿用短的「最終頭目 7:48 後・封隙 0/3」；最終頭目出現後「打倒最終頭目就過關・封隙已削弱 30%」。
- 結算資料：`clear_route`（`final_boss`／`seals`）、`clear_route_text`、`seals_completed`、`final_boss_weaken_pct`、`time_limit`、`seal_bonus_gold`。
- 測試 `content_r94_finale_test`：舊寫法 24 項失敗 14 項；新寫法 66 項全過。

### 4. 自動戰鬥（P1）
- 手機第一局、或還沒完成第一次封隙前預設關；之後照玩家上次的選擇（沒選過就開）。
- 自動戰鬥（新的 `auto_battle_enabled`）只管旋斬與移動，升級一定跳選卡畫面；`auto_upgrade_enabled` 遊戲本身不再打開，只留給測試與試玩機器人。
- 自動戰鬥時封隙開著，隊長自己走進封隙；玩家推搖桿或鍵盤就交還。
- 測試在 `content_r94_first_run_test`。

### 5. 戰鬥上方資訊減量、白話（P1）
- 新手期（第一次過關前）：單純連斬框與小地圖（含關卡名）不顯示，只留 HP、時間、目標行；頭目、護衛出現時照常顯示頭目血量。過關後恢復。
- 連斬框說明小字 10px → 12px。
- 白話：「攻勢間隙」→「攻擊空檔」、「攻勢生效」→「攻擊中」、「隊長走進封隙中心」→「隊長走進發光的圈」、第二階段大字「裂隙過熱・首領第二階段（PHASE II）」→「頭目變強了・第二階段」。
- 測試在 `content_r94_hud_pacing_test`。

### 6. 節奏（P1）
- 商亭至少隔 60 秒：第 1 關由 115、150 秒（隔 35 秒）改成 115、175、240、330 秒。
- 開局升級：開局 60 秒經驗打 0.35 折、60～120 秒回到全額；每級需求至少 60×等級+60，第 15 級起照原曲線。新存檔前 60 秒選卡由 13 次（前 21 秒 7 次）降為 4 次（17.9、26.2、37.9、51.6 秒）。
- 大字提示：關卡名、頭目名、第二階段在 6 種尺寸都不超出畫面、不蓋目標行（放大 1.96 倍後重新縮字、放在上方資訊列下面）。
- 測試 `content_r94_hud_pacing_test`：舊寫法 594 項失敗 92 項；新寫法 582 項全過（項數依畫面情況略有不同）。

### 7. B 線轉來的
- 擊殺／金幣：1 萬以上寫「1.2萬」「12萬」「1.2億」，放不下先拿掉空格再縮成一個字；直拿擊殺框至少 80 寬。8 種尺寸 × 8 種數字都放得下、字 ≥12px。
- 手機橫拿暫停→設定：「複製種子／重看教學」併進勾選格，不捲動就完整看得到（截圖橫 003 的問題）。
- 手機橫拿「選單」展開在畫面右側（寬度 62% 以右找空位，讓開分數、暫停、任務列與右下按鈕，展開時小地圖讓位）；點戰場任何地方就收起，這一下照常給搖桿。

### 8. C 線轉來：繼續戰鬥時同步錢包
- 原因：繼續上次戰鬥只做 `gold = snap.gold`，錢包 `wallet_gold` 沒跟上；撤退後花了錢再繼續，下一次撿金幣就把花掉的錢加回錢包。
- 修法：繼續戰鬥以錢包為準（局內金幣＝錢包），存戰鬥進度時錢包一起存檔。C 線用到的 `wallet_gold`、`gold`、`game_running`、`spend_gold()`、`_save_campaign()`、`_load_campaign()`、`campaign_save_path`、`apply_current_meta_progress_to_member()`、`get_outgoing_damage_multiplier()` 名稱與行為都沒改。
- 測試 `content_r94_resume_wallet_test`：舊寫法 19 項失敗 6 項（花 250 後繼續，金幣從 300 變回 560）；新寫法 19 項全過。

## 照新規格更新的舊測試（沒有刪測試、沒有放寬門檻）
- `content_r49`、`content_r51_teach`、`content_r52_seal`、`content_r53_seal_visible`、`content_r93_5_notice_lane`：開頭加一行「帶領已完成」的存檔設定。這幾支測的是陣形教學本身，新存檔的第一道封隙現在先走帶領步驟。
- `content_r6`：「攻勢間隙」改期待「攻擊空檔」。
- `r39_mobile_hud`、`r36_touch_clearance`：自動戰鬥開關改看 `auto_battle_enabled`（不再替玩家選卡）。
- `gameplay_cap`：撿取經驗的期待值照開局經驗倍率算，仍然檢查「每顆都照同一規則進帳、溢出不少」。
- `r14_regression`：第二階段大字改找「第二階段」。

## 網頁版與截圖
- 兩版都照 deploy-web 的匯出步驟：匯出、`finalize_r25_web_export`、`check_r44_packaged_assets`、`test_r41_mobile_startup --html` 都過；新版 `test_r33_web_smoke` 也過。
- 截圖（`docs/evidence/r94/`，iPhone 390×844、安卓橫拿 915×412、iPad 1024×1366）：`*_t01_title`（關卡名大字與第一張提示卡）、`*_t04_coach`、`*_t11_first_seal`（帶領步驟／舊版陣形教學）、`*_seal_after`（走進光圈後封隙 1/3）、`*_pause_settings`、`android_menu_open`、`android_menu_after_field_tap`、`iphone_after_seal_under_controls_pointer`。
- 軟體繪圖幀數（和回歸同時跑、機器很忙時量的，只能參考）：新版 iPhone 6、安卓 18、iPad 6 幀；舊版 4、4、7 幀。效能 p95 閘門沒有在乾淨機況重量（同時有其他線與影片產線在跑）。

## 完整回歸
- 照 `deploy-web.yml` 的 regression 清單（含本輪新加 5 支），Godot 4.7.2 無頭、換成 Unix 換行、使用者資料夾清空後從全新狀態跑：**176 支全過**（1444 秒）。
- 前一次同樣的完整回歸是 175/176：`combat_clarity_r51` 的 desktop/veil 有 1 格「封隙標記的連線穿過文字」。單獨重跑（全新設定檔、全部情境）新舊兩版都過，C 線報告也記過這支在機器忙時偶發 1 格；最後一次完整回歸也過。
- 字型：新加的中文字都在字型子集裡（子集大小不變 1,549,880 位元組）。秘密掃描 0 筆。舊版號 `content-r93.5` 在五個版號檔 0 筆。
- 封隙震動：本分支沒有 `haptics.gd`，呼叫端照樣跑、不報錯；把 A2（`dc3bd32`）的 `haptics.gd` 與 `player_settings.gd` 暫時放進來跑 `content_r94_finale_test`，封隙完成時確實送出 `pulse("seal")`（測完已移除，沒有提交 A2 的檔）。

## 沒做到／限制
- 陣形名稱「楔形／圓陣／散兵」沒有改名（按鈕、徽章、測試都綁這三個名字）；白話只改了任務列上的術語與教學。
- 新手期只收起連斬框與小地圖；擊殺／金幣框與右側按鈕列（戰報、村莊、補給、抽卡）照舊顯示。
- 結算畫面顯示過關方式要由 C 線的 `r4_result_screen.gd` 讀 `clear_route_text`，本線只提供資料。
- 沒有新圖，不需要 gpt-image-2，沒有缺件。

## 四線合併與最終驗證結果（`1.1.2-content-r94`）

- 已完成 **R94B + R94A1 + R94A2 + R94C** 四線整合並補齊跨線銜接：`formation_relay.gd` 封隙完成直接呼叫 `Haptics.pulse("seal")`、`r4_result_screen.gd` 勝利結算顯示 `clear_route_text` 與封隙金幣獎勵。
- **字型與美術閘門**：`check_ui_glyphs.py` 缺字 0（1,462 字全涵蓋）；`check_sprite_luminance.py --runtime` 13 種敵人 × 11 種關卡色調全過。
- **整合回歸（全綠，0 failures）**：
  - R94B：`menu_panels`（2,475）、`world_select`（166）、`gacha_reward`（37）
  - R94A1：`first_run`（211）、`seal_marker`（163）、`finale`（65）、`hud_pacing`（582）、`resume_wallet`（19）
  - R94A2：`readability`（40）、`camera`（16）、`level_hp`（71）、`ad_claim`（48）、`summon_cards`（60）、`haptics`（28，`hooked=true`）、`resume_hp`（17）
  - R94C：`gold_upgrades`（480）、`login_gift`（552）
  - 修正回歸：`R93_2_NATIVE_METRICS_TEST`（24）、`R14RegressionTest`、`combat_clarity_r51_test`（45，`link_cross_frames=0`）
