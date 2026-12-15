# R95 交付報告：零孤兒路線補缺

版本：1.2.0-content-r95（project.godot / export_presets / README / 快取版號 / native/build-config.json / finalize_r25_web_export.py 同步，version code 19→20；新測試補 .uid 配對檔）

## 變更摘要
- meta_progress.gd：新增 story_chapter_rewards_claimed（存檔 r79 新鍵，舊存檔遷移不追溯重發）；主線首通同時發劇情獎、劇情通關同時發主線首通獎；一鍵全領與村莊徽章納入 NPC 任務＋劇情支線；契約試煉結算支援契約倍率。
- game_manager.gd：無效關卡 toast+警告；深淵限時過層/通關；get_dungeon_seal_speed_multiplier；金脈 5 秒磁吸窗；get_active_contract_reward_multiplier 並傳入結算。
- formation_relay.gd：封隙倍率納入地宮疾步賜福（上限 1.60→1.85）。
- hero.gd / bonus_stage_catalog.gd：金脈移速統一引用 MOVE_SPEED_BONUS=0.20。
- enemy.gd：寶箱怪擊破觸發磁吸窗＋金幣雨，磁吸窗內掉落比照磁暴回收。
- village_story_link_catalog.gd：crit_chance 改名 crit；meta 讀取同步。
- hud.gd：撤退兩段確認（再按一次確認撤退，繼續時復原）、桌機戰場自動戰鬥鈕、手機裝備浮層、刪除複製種子死碼。
- level_up_screen.gd / r4_result_screen.gd：Esc 行為定義（升級選第一張、結算回主選單）；特殊副本結算依模式回專屬子頁。
- realm_hub_board.gd：圖鑑里程碑就緒改用 milestone_owned 與領取同口徑。
- 新測試 scripts/debug/content_r95_anti_orphan_test.gd（20+ 檢查）接入 deploy-web.yml。

## 驗證
- 字型：新介面字全數已在現行子集（missing=0 本機字元比對），字型檔未變 1,549,820/1,550,000。
- CI 與線上實測：見提交後 Deploy Web 結果（本文件提交時待跑，結果於回報註記）。

## 未做/取捨
- 暫停四頁與主選單隱藏列保留（理由見 OPTIM_PLAN_CONTENT_R95.md）。
- Phase E 四裝置實機截圖以 CI Playwright 閘門與線上版為準；本機無 Godot 執行檔，不宣稱本機實跑。
