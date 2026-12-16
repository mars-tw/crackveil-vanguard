# 工單 R96：玩法深化收尾 × 廣告變現上架整備（OPTIM_PLAN_CONTENT_R96）

- **工單編號**：`CONTENT-R96`
- **建立時間**：`2026-12-16`
- **基底版本**：`main` `HEAD = a24c50a`（`1.2.0-content-r95`，`nativeBuild = 20`）
- **前序已完成**：v2.0 零孤兒架構重構（`8cda6b8`、`e850bcb`）＋ Muse R95 補缺波（`ed6f4bb`..`a24c50a`），`Deploy Web` 皆全綠上線。
- **本工單目標**：收斂規劃書（v2.0）內尚未深化實作的 **5 項核心玩法／數值缺口（Track A）**，並同步整備 **廣告變現與雙平台上架前置（Track B）**，兩軌可獨立拆單推進、互不阻塞。

---

## Track A（R96-A）：玩法深化與數值體驗收尾（純程式，CI 可全自動驗收）

### A1. 傷害 `5.5×` 硬上限改為平滑軟衰減曲線
- **現況問題**：`scripts/autoload/meta_progress.gd`（`get_damage_multiplier()`，約 L842–L844）以 `minf(5.5, ...)` 硬封頂，導致中後期突破、天賦、套裝投資數學歸零。
- **施工規格**：
  - `raw <= 4.5` 維持 `1:1` 線性成長（不影響前中期節奏與既有平衡）。
  - `raw > 4.5` 改採平滑漸近軟衰減公式：`4.5 + 5.0 * (1.0 - exp(-(raw - 4.5) / 5.0))`（漸近上限 `9.5×`，嚴格單調遞增，每點後期投資皆有感）。
- **連動測試更新**：
  - `scripts/debug/content_r62_pool_expansion_test.gd`（L67）
  - `scripts/debug/content_r66_flow_expansion_test.gd`（L56）
  - `scripts/debug/content_r67_boss_drops_trials_test.gd`（L34）
  - 上述上限斷言由 `<= 5.5` 同步更新至軟衰減上界 `<= 9.5`，並補驗超過 `5.5` 原始倍率時仍單調遞增。

### A2. 天賦樹「戰術手感特化」實裝
- **現況問題**：`scripts/services/talent_tree_catalog.gd`（L7–L20）9 節點目前仍為扁平百分比數值（攻／血／爆／移速／封隙／殘響／拾取），缺乏操作手感差異。
- **施工規格**（保留既有 9 個 `id` 與舊存檔等級，不沒收已點天賦）：
  - **猛攻系（Offense）**：加入「旋斬／技能冷卻縮減或回能增幅」（接通 `scripts/heroes/hero.gd`）。
  - **生存系（Survival）**：加入「完美閃避護盾強化／無敵窗微幅延長」（接通 `scripts/heroes/hero.gd`）。
  - **財富／戰術系（Fortune）**：加入「陣形切換冷卻縮減」（接通 `scripts/services/formation_relay.gd`）。
  - 所有天賦敘述**嚴格複用現有字集漢字**，不得導致字型檔超標。
- **驗收重點**：新測試對比天賦 Lv.0 vs Lv.5，實證冷卻時間／護盾量／陣形換陣冷卻於戰場邏輯真實生效。

### A3. 成就發獎 & 22 項區域精通報酬現代化
- **現況問題**：
  - `scripts/autoload/achievement_progress.gd`（L7–L58）10 項成就解鎖僅跳提示，發放 `0` 殘響／券。
  - `scripts/services/expedition_catalog.gd`（L6–L31）22 項區域機制精通獎勵仍停留在早期 `4 / 6` 殘響，與現行養成經濟嚴重脫節。
- **施工規格**：
  - **10 項成就補獎**：每項成就配置一次性獎勵（一般成就 `150 殘響 + 1 券`、里程碑成就 `300 殘響 + 2 券`），於 `MetaProgress` 新增存檔鍵 `achievement_rewards_claimed` 並納入成就／總覽領取；舊存檔不扣回、已領不重發。
  - **22 項區域精通上修**：基礎機制目標上修為 `200 殘響`、通關精通目標上修為 `400–600 殘響`（依關卡序號遞增，高階關附核心或契約券）；舊存檔已標記 `expedition_claimed` 者不追溯重發。
  - **經濟護欄**：確保新存檔第 1 天一鍵全領仍遵守 `content_r94_3b_daily_rewards_test.gd` 契約（單日券上限 `<= 20`，成就可採手動於成就頁領取或不計入新手首日簽到額度）。
- **連動測試更新**：
  - `scripts/debug/content_r48_test.gd`（L231、L258–L262）
  - `scripts/debug/expedition_integration_test.gd`（L55、L75）
  - `scripts/debug/expedition_progress_test.gd`

### A4. 頭目半血啟動關卡地形機制 & 深淵 1–10 階難度梯次
- **現況問題**：
  - `scripts/enemies/enemy_spawner.gd`（L256–L282）已實裝 Boss Rush 連續真王與 `void_vortex` / `celestial_nova`，但頭目半血（HP `<= 50%`）尚未觸發對應關卡地形機制。
  - 深淵三層地城目前僅有固定 1–3 層，通關第 3 層後尚無可推進的 `1–10` 難度階數。
- **施工規格**：
  - **頭目半血地形機制**：於 `scripts/enemies/enemy.gd` 與 `scripts/arena/arena.gd` 串接 Boss Phase 2 事件，當 Boss Rush / 世界王頭目首次跌破 `50% HP` 時，觸發明確警示並啟動該王所屬地貌機制（如藤蔓纏繞／火環／雷柱／冰牆／影槍），單王只觸發一次轉階段。
  - **深淵難度 1–10 階**：於 `scripts/services/dungeon_catalog.gd`、`scripts/autoload/meta_progress.gd`、`scripts/autoload/game_manager.gd` 擴充 `abyss_max_unlocked_tier`（預設 `1`，上限 `10`，通關當前最高階第 3 層解鎖下一階）與 `abyss_selected_tier`；隨階數提升敵人血量／攻擊倍率與核心／殘響掉落倍率，並於入口卡片提供階數切換鈕。

### A5. 橫向活村莊 3 隻實戰戰寵巡邏 & 雙等級呈現收斂
- **現況問題**：
  - `scripts/ui/village_sidescroll_overlay.gd`（L636–L655）已加入先鋒隊員村內走動，但 3 隻實戰戰寵尚未在村莊巡邏互動。
  - `scripts/services/village_progression_catalog.gd`（L3）仍保留 `MAX_LEVEL := 30` 冒險等級，與村莊復興 Lv.1–4 並行顯示。
- **施工規格**：
  - **實戰戰寵進駐村莊**：讀取 `scripts/services/pet_catalog.gd` 與玩家已解鎖／出戰戰寵，於橫向村莊繪製最多 3 隻戰寵巡邏動畫（跟隨隊長或於營火／廣場間踱步）與點擊互動氣泡。
  - **雙等級呈現收斂**：所有玩家可見 UI 統一以「村莊復興 Lv.1–4（綁主線 1–10 關）」為主等級顯示；底層 `village_progression_catalog.compute_level()` 保留相容函式供 `content_r64_village_ux_test.gd` 與 `content_r94c_login_gift_test.gd` 通過（若決定連同底層刪除，須同步改寫該兩支測試）。

---

## Track B（R96-B）：廣告變現落地與雙平台上架整備（決定真實廣告收益）

> [!IMPORTANT]
> 目前 `native/admob-config.json` 已填入正式 AdMob 發布商 ID（`pub-7093461193478903`），但 AdMob **僅於正式簽章的 Release 原生 App（iOS / Android）計費**；GitHub Pages 網頁版與 Debug 測試包皆不產生實際收益。

### B1. 佈署 `app-ads.txt`（最高優先，避免 AdMob 流量驗證失敗）
- **檔案內容**：
  ```text
  google.com, pub-7093461193478903, DIRECT, f08c47fec0942fa0
  ```
- **佈署路徑要求**：
  - AdMob 爬蟲**只抓取開發者網域根目錄** `https://<domain>/app-ads.txt`（不抓子路徑 `/crackveil-vanguard/app-ads.txt`）。
  - 若使用 GitHub Pages，須放於帳號根站台倉庫 `mars-tw/mars-tw.github.io` 根目錄（即 `https://mars-tw.github.io/app-ads.txt`），並將 App Store / Google Play 商店頁「開發者網站」填為 `https://mars-tw.github.io`（或自有網域）；同時專案內備份一份於 `web/app-ads.txt`。

### B2. 驗證雲端原生建置管線（`.github/workflows/native-export.yml`）
- **現況**：`native/README.md` 註記 `.github/workflows/native-export.yml`（Linux Android + macOS 15 / Xcode 26.3 iOS）尚待實際手動觸發驗證。
- **施工規格**：
  - 手動觸發 `native-export.yml`，確認 Android（未簽署 Release APK/AAB，API 36 / ARM64）與 iOS（未簽署 Xcode archive）雙雙綠燈產出。
  - 核對 `native/build-config.json`、`export_presets.cfg`、`native/admob-config.json` 與 `tools/check_r37_release_assets.py` 全部一致，確認 Release 旗標為非 Debug 且讀入正式 AdMob Unit ID。

### B3. 雙平台正式簽章、商店送審與 AdMob UMP（需開發者帳號操作）
- **Android Google Play**：使用正式 Upload Keystore 簽署 AAB → 上傳 Play Console 內部測試／正式版 → AdMob 後台連結 Google Play 應用程式。
- **iOS App Store**：於 Mac / Xcode 使用正式 Distribution 憑證簽署 Archive → 上傳 TestFlight／App Store 審核 → 核對 `PrivacyInfo.xcprivacy`、`SKAdNetworkItems` 與 `NSUserTrackingUsageDescription` → AdMob 後台連結 App Store。
- **AdMob UMP 隱私同意**：於 AdMob 後台開啟 GDPR 與 iOS IDFA（ATT）訊息，避免歐洲與 iOS 廣告填充率受限。

### B4. Web 網頁版真實獎勵廣告橋接（選配）
- **現況**：`scripts/services/ad_reward_catalog.gd`（L193）已預留 `window.CrackveilRewardedAds.showRewarded`，但 `web/` 目前無對應實作，網頁版僅走 5 秒體驗倒數。
- **選配方案**：若希望網頁版直接產生廣告收益，須選擇其一平台申請通過後於 `web/` 實作橋接：
  1. **Google AdSense H5 Games Ads（`adBreak` API）**（自有網域／GitHub Pages 適用）。
  2. **遊戲入口站 SDK（Poki / CrazyGames / itch.io 合作方案）**。

---

## Track C（R96-C）：刻意保留項與工作區收尾

- **刻意保留（本輪不動，除非明確拍板翻修 100+ 支舊合約測試）**：
  - 主選單隱藏列 `visible=false`（玩家不可達，由 `content_r94` 系列測試守門）。
  - 暫停選單第 4 頁「村莊（戰中只讀守衛，禁止出擊）」（由 `content_r93_4_pause_village` 守門）。
  - 獨立 `WorldMap.tscn` 場景（由 `R34CampaignTransitionTest` 守門）。
- **收尾項目**：
  - 補拍 R95＋R96 合併後 4 裝置靜音實機截圖（手機直 `390×844`、手機橫 `844×390`、平板、桌機），存入 `docs/evidence/r96/`。
  - 清理本機未提交雜檔（`assets/art/r35|r36|r38/qa/` 與非預期 `.import` 異動），確保提交前 `git status` 乾淨。

---

## 品質閘門與紅線（R96 全程必守）

1. **字型容量硬紅線**：`NotoSansCJKtc-Regular-UI-Subset.otf <= 1,550,000 bytes`（現行 `1,549,820`，僅剩 `180 bytes` 餘裕）；所有新文案嚴格複用現有字集，並執行 `build_font_subset.py` + `check_ui_glyphs.py` 驗證 `missing=0`。
2. **本機 100% 靜音鐵律**：所有本機 Godot 測試與截圖一律強制加上 `--audio-driver Dummy`（使用者錄音中嚴禁發出聲音）。
3. **舊存檔零破壞遷移**：新欄位皆具安全預設值；已領獎勵不重發、既有玩家進度與資源絕不扣回。
4. **先紅後綠新回歸測試**：新增 `scripts/debug/content_r96_deepening_test.gd`（含配對 `.uid`）涵蓋 A1–A5 全數契約，接入 `.github/workflows/deploy-web.yml`。
5. **版號同步與上線確認**：若上版發佈，同步更新 `project.godot`、`export_presets.cfg`、`README.md`、`native/build-config.json`（`nativeBuild: 20 -> 21`）與 `finalize_r25_web_export.py` 至 `1.2.0-content-r96`，交付報告寫入 `docs/CODEX_RESPONSE_CONTENT_R96.md`，並盯至 `Deploy Web` 全綠 exit 0 與線上版 `HTTP 200` 才結案。
