# CODEX_RESPONSE_R94：實機體驗優化 A1 線（戰鬥流程與新手引導）

- 分支 `cv-r94`，起點 `8caa085`（已含 B 線選單修改）。內容版本改為 `1.1.2-content-r94`（`project.godot`、`native/build-config.json`、`tools/finalize_r25_web_export.py`、`export_presets.cfg`、`README.md`）。
- 計畫：`docs/OPTIM_PLAN_R94.md`。截圖：`docs/evidence/r94/`（左／上是 `8caa085` 匯出的網頁版，右／下是本輪）。
- 新檔：`scripts/services/first_run_flags.gd`（新手引導旗標，自己的 `user://crackveil_first_run.cfg`）、`scripts/services/stage_finale.gd`（時間上限、最終頭目、封隙獎勵、目標行）、4 支測試 `scripts/debug/content_r94_*_test.gd`。
- 改的檔（都在 A1 擁有範圍）：`game_manager.gd`、`arena.gd`、`enemy_spawner.gd`、`formation_relay.gd`、`encounter_pressure.gd`、`hud.gd`、`first_run_guide.gd`、`combat_readout.gd`、`r36_minimap.gd`、`battle_layout.gd`、`deploy-web.yml`（新測試加在清單最後）。

## 四線合併與最終驗證結果（`1.1.2-content-r94`）

- 已完成 **R94B + R94A1 + R94A2 + R94C** 四線整合並補齊跨線銜接：`formation_relay.gd` 封隙完成直接呼叫 `Haptics.pulse("seal")`、`r4_result_screen.gd` 勝利結算顯示 `clear_route_text` 與封隙金幣獎勵。
- **字型與美術閘門**：`check_ui_glyphs.py` 缺字 0（1,462 字全涵蓋）；`check_sprite_luminance.py --runtime` 13 種敵人 × 11 種關卡色調全過。
- **整合回歸（全綠，0 failures）**：
  - R94B：`menu_panels`（2,475）、`world_select`（166）、`gacha_reward`（37）
  - R94A1：`first_run`（211）、`seal_marker`（163）、`finale`（65）、`hud_pacing`（582）、`resume_wallet`（19）
  - R94A2：`readability`（40）、`camera`（16）、`level_hp`（71）、`ad_claim`（48）、`summon_cards`（60）、`haptics`（28，`hooked=true`）、`resume_hp`（17）
  - R94C：`gold_upgrades`（480）、`login_gift`（552）
  - 修正回歸：`R93_2_NATIVE_METRICS_TEST`（24）、`R14RegressionTest`、`combat_clarity_r51_test`（45，`link_cross_frames=0`）
