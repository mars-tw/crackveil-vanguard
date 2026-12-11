# CODEX_RESPONSE_R94：實機體驗優化 A1 線（戰鬥流程與新手引導）

- 分支 `cv-r94`，起點 `8caa085`（已含 B 線選單修改）。內容版本改為 `1.1.2-content-r94`（`project.godot`、`native/build-config.json`、`tools/finalize_r25_web_export.py`、`export_presets.cfg`、`README.md`）。
- 計畫：`docs/OPTIM_PLAN_R94.md`。截圖：`docs/evidence/r94/`（左／上是 `8caa085` 匯出的網頁版，右／下是本輪）。
- 新檔：`scripts/services/first_run_flags.gd`（新手引導旗標，自己的 `user://crackveil_first_run.cfg`）、`scripts/services/stage_finale.gd`（時間上限、最終頭目、封隙獎勵、目標行）、4 支測試 `scripts/debug/content_r94_*_test.gd`。
- 改的檔（都在 A1 擁有範圍）：`game_manager.gd`、`arena.gd`、`enemy_spawner.gd`、`formation_relay.gd`、`encounter_pressure.gd`、`hud.gd`、`first_run_guide.gd`、`combat_readout.gd`、`r36_minimap.gd`、`battle_layout.gd`、`deploy-web.yml`（新測試加在清單最後）。

（各項細節、測試數字、回歸結果見下方，最後更新於提交前。）
