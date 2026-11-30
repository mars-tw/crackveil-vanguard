# Crackveil Vanguard — R63 玩家刷怪榜與先鋒 PvP 競技場總結 (`0.92.0-content-r63`)

## 新增兩大競爭玩法系統

1. **先鋒 PvP 競技場（[pvp_arena_catalog.gd](file:///C:/Users/digimkt/Desktop/遊戲/rift-survivors/scripts/services/pvp_arena_catalog.gd)）**
   - 整合全隊傷害、最大生命、爆擊率、移速與突破階級計算**小隊總戰力**。
   - **6 大競技段位**：`見習先鋒` → `淬鋒守望` → `破界戰將` → `星輝統領` → `傳說先鋒` → `裂隙王者`（2500+ 積分）。
   - **雙對決模式**（每次自動匹配 `穩勝`／`均勢`／`越級` 三組對手）：
     - **即時戰力對決**：一鍵開打、結算積分增減、3 連勝以上額外殘響加成、契約券與鍛造核心。
     - **60 秒實戰刷怪競速 PvP**：實際進入戰場與對手目標擊殺數（45／75／110 擊殺）競速，超車勝出領取雙倍殘響＋額外積分與契約券，戰鬥 HUD 即時顯示 `PvP 對決` 倒數與擊殺數。

2. **玩家刷怪榜（[leaderboard_catalog.gd](file:///C:/Users/digimkt/Desktop/遊戲/rift-survivors/scripts/services/leaderboard_catalog.gd)）**
   - 所有模式結算（主線、無盡、地宮、高塔、金庫、世界王、PvP）自動累計至 `total_lifetime_kills` 與 `best_run_kills`。
   - **3 榜單即時切換**：`累計刷怪榜`｜`單局最高榜`｜`PvP 積分榜`，高亮顯示玩家即時排名。
   - **4 項衝榜里程碑大獎**：進入前 10 名、前 5 名、前 3 名、第 1 名各可領取高額殘響、契約券與鍛造核心（最高 +5,000 殘響、+60 券、+40 核心）。

## 驗證結果

- `build_font_subset.py`：PASS（1,549,060 bytes，零字形膨脹、低於 1.55 MB 上限）
- `content_r63_pvp_leaderboard_test.gd`（13/13 PASS）及 `R62`～`R52`、`R14`/`R29`/`R39`/`R44`/`ContentR4` 與全資產／Web 門檻：**全數 PASS，0 錯誤**。
