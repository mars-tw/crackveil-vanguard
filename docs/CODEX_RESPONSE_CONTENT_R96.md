# R96 交付報告：玩法深化收尾 × 廣告變現上架整備

- **版本**：`1.2.0-content-r96`（`project.godot` / `export_presets.cfg` / `README.md` / `native/README.md` / `native/build-config.json` / `tools/finalize_r25_web_export.py` 全數同步，`nativeBuild: 20 → 21`）
- **工單來源**：`docs/OPTIM_PLAN_CONTENT_R96.md`（基底：`main` `a24c50a`）

## Track A（玩法與數值深化）變更摘要
1. **A1 傷害軟衰減曲線**（`scripts/autoload/meta_progress.gd`）：
   - `get_damage_multiplier()` 改用 `_apply_damage_soft_decay(raw)`：`raw <= 4.5` 維持線性、`raw > 4.5` 平滑漸近至 `9.5×`（嚴格單調遞增），解除後期 `5.5×` 死上限。
   - 同步更新 `content_r62_pool_expansion_test.gd`、`content_r66_flow_expansion_test.gd`、`content_r67_boss_drops_trials_test.gd`。
2. **A2 天賦樹戰術手感特化**（`scripts/services/talent_tree_catalog.gd`、`scripts/autoload/meta_progress.gd`、`scripts/heroes/hero.gd`、`scripts/heroes/squad_manager.gd`、`scripts/services/formation_relay.gd`）：
   - 保留原 9 節點 `id` 與舊存檔等級，新增 `cleave_cd`、`skill_cd`、`dodge_shield`、`dodge_invuln`、`formation_cd` 戰術詞條，全面接通隊長旋斬／衝刺冷卻、完美閃避護盾與無敵窗延長、全隊換陣冷卻縮減（單一來源計算、零雙重套用、Lv.0 行為 100% 不變）。
3. **A3 成就發獎 & 22 項區域精通報酬現代化**（`scripts/autoload/achievement_progress.gd`、`scripts/services/expedition_catalog.gd`、`scripts/autoload/meta_progress.gd`、`scripts/ui/realm_hub_board.gd`）：
   - 10 項成就全數配置一次性殘響＋契約券獎勵（普通 `150 殘響 + 1 券`、里程碑 `300 殘響 + 2 券`），新增 `[r96]` 存檔鍵 `achievement_rewards_claimed` 與領獎函式，並修復 `realm_hub_board.gd` 原呼叫不存在 `get_all_definitions()` 導致成就顯示 `0/10` 的 Bug，於 `MasteryArchiveCard` 補上「領取成就獎勵」鈕（維持首日一鍵全領券 `<= 20` 契約）。
   - 22 項區域機制精通獎勵上修為 `200` 殘響（基礎機制）與 `400–600` 殘響＋`1` 核心（精通通關，合計 `7,720` 殘響＋`11` 核心），舊存檔已領項不重發；同步 `content_r48_test.gd`、`expedition_integration_test.gd`、`expedition_progress_test.gd`。
4. **A4 頭目半血啟動關卡地形機制 & 深淵 1–10 階難度梯次**（`scripts/services/dungeon_catalog.gd`、`scripts/autoload/game_manager.gd`、`scripts/enemies/enemy.gd`、`scripts/enemies/enemy_spawner.gd`、`scripts/arena/arena.gd`、`scripts/ui/realm_hub_board.gd`）：
   - Boss Rush、世界王、深淵第 3 層王與高塔王血量首次跌破 `50%` 時觸發一次 Phase 2 警示與所屬地貌真實地形衝擊（藤蔓環／火環／雷柱／冰牆／影槍／齒輪震波等），戰局結束與重置乾淨回收。
   - 深淵地宮擴充 `1–10` 難度階（第 1 階維持 `1.0×` 基準相容舊測試），通關第 3 層解鎖下一階並加碼核心與契約券；`MetaProgress` 持久化 `abyss_max_unlocked_tier` / `abyss_selected_tier`，`RealmHubBoard` 新增 `AbyssTierCard` 上下階切換器。
5. **A5 橫向活村莊 3 隻實戰戰寵巡邏 & 雙等級收斂**（`scripts/ui/village_sidescroll_overlay.gd`、`scripts/ui/realm_hub_board.gd`）：
   - 活村莊直接讀取 `pet_catalog.gd` 128×128 實景圖集（零 SVG），依持有戰寵與村莊復興 Lv.1–4 派出最多 3 隻實戰戰寵（焰尾靈狐、星雷羽鷹、翠玉靈兔）巡邏走動並支援點擊對話氣泡。
   - 活村莊與看板 `VillageGuideCard` 統一呈現「村莊復興 Lv.X／4（主線 N／10 關）」。

## Track B（廣告變現與原生上架整備）變更摘要
1. **B1 `app-ads.txt`**：新增 `web/app-ads.txt`（`google.com, pub-7093461193478903, DIRECT, f08c47fec0942fa0`）並整合至 `tools/finalize_r25_web_export.py` 隨 Web 匯出輸出；同時實測確認根網域 `https://mars-tw.github.io/app-ads.txt` 已回傳 `HTTP 200` 且內容一致。
2. **B2 原生匯出關鍵地雷修復**：
   - `export_presets.cfg` `[preset.2]`（Android APK unsigned）啟用 `gradle_build/use_gradle_build=true`（`min_sdk="24"`、`target_sdk="36"`），修復 Poing AdMob v5.1.0 拒絕非 Gradle APK 匯出導致遺漏廣告 SDK 的問題；`tools/export_mobile.py` 調整為先安裝 Android build template 再匯出 APK 與 AAB。
   - `export_presets.cfg` `[preset.3]`（iOS Xcode unsigned）修正 `privacy/tracking_enabled=true`，對齊 `PrivacyInfo.xcprivacy` 4 項 `used_for_tracking=true` 與 ATT 追蹤聲明。

## 驗證結果（全程 `--audio-driver Dummy` 靜音執行）
- **新回歸測試**：`scripts/debug/content_r96_deepening_test.gd`（配對 `.uid`）接入 `.github/workflows/deploy-web.yml` → **`R96_DEEPENING_TEST checks=55 failures=[]`**。
- **核心回歸（24 支腳本＋場景）**：`content_r95_anti_orphan`（25/25）、`content_r93_2_safe_area`（34,674/34,674）、`content_r94b_menu_panels`（2,619/2,619）、`content_r93_4_pause_village`（7,356/7,356）、`content_r94_3b_tablet_text`（2,153/2,153）、`content_r94_3b_daily_rewards`（111/111）、`content_r94c_login_gift`（543/543）、`content_r48`（64/64）、`expedition_integration`（77/77）、`expedition_progress`（148/148）、`R14`、`R29`、`R42`、`CombatR33` 全綠。
- **字型與資產閘門**：`NotoSansCJKtc-Regular-UI-Subset.otf = 1,549,820 / 1,550,000 bytes`、`UI_GLYPHS_PASS chars=1473 missing=0`、`R37_RELEASE_ASSETS_PASS 32/32`、`R38`、`R44`、`C2PA`、亮度檢查與 3 支 Node Web 啟動測試全綠。
- **四裝置實機無聲截圖**：存於 `docs/evidence/r96/`（`390×844` 活村莊三戰寵巡邏、`844×390` 深淵 1–10 階切換、`1024×1366` 成就領獎與統一復興標題、`1280×720` 頭目半血地形衝擊實景）。
