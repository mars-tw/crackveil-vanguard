# Crackveil Vanguard — R59 爽玩百倍廣告補給總結 (`0.88.0-content-r59`)

## 核心設計：×100 倍選看激勵廣告補給（零強制彈窗）

1. **4 款百倍爽玩激勵廣告禮包** — `scripts/services/ad_reward_catalog.gd`
   - **百倍殘響狂潮箱 ×100**（`ad_shards_100x`）：**+10,000 殘響**＋150 賽季 XP（一般單局 ~100 殘響的 100 倍）
   - **百倍契約券抽爆包 ×100**（`ad_tickets_100x`）：**+100 張裂隙契約券**＋150 賽季 XP（直接十連抽 10 次爽抽多件 SSR）
   - **百倍鍛造核心箱 ×100**（`ad_cores_100x`）：**+100 顆鍛造核心**＋150 賽季 XP（直接衝滿 Lv.5 突破與傳說聖物詞條）
   - **全能百倍爽玩大禮包 ×100**（`ad_mega_bundle_100x`）：**+5,000 殘響＋50 契約券＋50 鍛造核心＋500 賽季 XP**
2. **原生 AdMob 設定與跨平台橋接** — `native/admob-config.json`
   - 明確設定 `rewarded_optional_only`、`interstitialEnabled: false`、`bannerEnabled: false`、`rewardMultiplier: 100`。
   - 預設內建 Google 官方測試 App ID 與激勵廣告單元 ID，待填入正式 AdMob ID 即可直接接上原生 iOS / Android 激勵廣告；網頁版自動進入爽玩預覽模式，玩家隨時可領取體驗。
3. **大廳專區與持久化**
   - `scripts/ui/realm_hub_board.gd` 新增「**百倍廣告補給 ×100**」專區與金色徽章 `assets/art/r58/emblem_ad100x.svg`。
   - `scripts/autoload/meta_progress.gd` 新增 `[r59]` 存檔欄位（`ad_rewards_claimed`、`ad_rewards_by_id`）與原子發放 API `claim_ad_reward()`。

## 驗證結果

- `content_r59_ad_rewards_test.gd`（14/14 PASS）、`R58`（28/28）、`R57`（36/36）、`R56`（28/28）、`R52_SEAL`（98/98）、`R54`/`R55`/`R14`/`R29`/`R39`/`R44`/`ContentR4` 與字型子集／全資產測試：**全數 PASS，0 錯誤**。
