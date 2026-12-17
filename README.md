# Crackveil Vanguard

[![Deploy Web](https://github.com/mars-tw/crackveil-vanguard/actions/workflows/deploy-web.yml/badge.svg)](https://github.com/mars-tw/crackveil-vanguard/actions/workflows/deploy-web.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

[商店截圖](docs/store/SCREENSHOTS.md) · [遊戲展示卡](docs/store/b29/index.html) · [繁中介紹](docs/store/METADATA_ZH_TW.md) · [App Store](https://apps.apple.com/tw/app/id6819988599)

怪潮從兩側湧來，該散開突圍，還是收成圓陣守住隊長？帶小隊跑十關主線、擊倒首領拿傳說裝備，或用八碼房號約朋友組隊挑戰世界王。

[![Crackveil Vanguard 封面](assets/art/r33/r33_keyart.png)](https://mars-tw.github.io/crackveil-vanguard/)

Crackveil Vanguard 是一款以小隊編成為核心的 2D survivors roguelite。從世界地圖選擇十個異變戰場，在連發火網中招募英雄、組合羈絆、選擇進化，清除怪群並挑戰各關 Boss。

目前本機版本：**1.2.3-content-r99**（與 `project.godot` 一致）。`main` 分支通過檢查後自動更新 GitHub Pages。


## R99 即時連線戰場

[手機瀏覽器進入戰場](https://crackveil-live.digimkt.workers.dev/) · [本機改版與驗收](docs/CODEX_RESPONSE_R98.md)

在首頁點「真人連線」，建立匿名代號。選擇雙人遠征、真人對戰或世界王團戰，再把 8 碼房號交給朋友。App 和瀏覽器可同房，代號各自保存在裝置上。單機仍能離線遊玩。連線戰場支援搖桿即時走位、衝刺、震波和共用怪物。App 的「存檔與戰績」可加密上傳完整單機進度，從新裝置用一次性配對碼連回。

R95 零孤兒路線：主線與劇情首通獎勵分開不再互吃、無效關卡出擊必有提示、深淵地宮每層限時與疾步賜福接通封隙、金脈移速 +20% 與寶箱怪 5 秒全圖磁吸金幣雨、契約結算倍率、結算與升級彈窗支援 Esc、撤退改兩段確認、村莊一鍵全領納入 NPC 與劇情支線。

R52 把評審看不懂的封隙規則和找不到的目標說清楚：頂欄改成「封隙上 N 人・需 3」，隊長站進封隙中心、隊員在隊長身邊站好才算，隊伍走開就是 0 人；封隙地上同時畫出人數牌和還要站幾秒，被算到的人腳下會亮圈。新存檔第一道封隙的教學那 6 秒，敵人進不了隊長和封隙身邊，教學句後面寫出陣形鈕在哪裡；全遊戲改用同一套說法「封隙」「回血」。月華花蕾換成白色六瓣月花加紫色倒數圈，花蕾在畫面外時，邊緣會出現箭頭和「走N秒」；楔形地面模板改成尖端朝移動方向的箭頭；第十關遠座離齒核至少是近座的 1.8 倍，基座上寫出各自的效果；判定字和傷害字會避開隊員。直式結算與整備的小字不小於 12 px，翻頁到底就停；已通關後的無盡結算改叫「無盡結束」，第一顆按鈕改成「回世界地圖」；遠征任務頁底部按鈕在小手機上也整顆露出。這一版目前在本機測試。[R52 計畫](docs/OPTIM_PLAN_CONTENT_R52.md)、[交付與驗證](docs/CODEX_RESPONSE_CONTENT_R52.md)

R51 修評審指出的「看不清楚」：結算、整備、世界地圖與遠征頁的文字不再被切掉，世界地圖點完關卡不再留下小提示框；戰鬥中的封隙圈、攻擊區和陣形導引改畫在隊員腳下，敵方名牌和「刺中 30」這類大字會避開隊員；新存檔第一道封隙的教學提早 2 秒出現、停留 6 秒，寫成「楔形封得快回8血，圓陣封得慢回16血，選錯扣血重來」；無盡結算寫出到達第幾波，擊殺分成關卡段和無盡段；隊伍腳下會畫出目前陣形的形狀（楔形 V 字、圓陣圓圈、散兵分散點），換陣時 0.3 秒變形。這一版目前在本機測試。[R51 計畫](docs/OPTIM_PLAN_CONTENT_R51.md)、[交付與驗證](docs/CODEX_RESPONSE_CONTENT_R51.md)

R50 讓世界地圖記住每個戰場最近一次無盡遠征。重選那一關時，可以看上回哪種攻擊沒處理好，以及下次要怎麼應對。[R50 計畫](docs/OPTIM_PLAN_CONTENT_R50.md)

R49 加入第一次封隙教學，調整手機戰鬥畫面、隊長與敵方預警的辨識方式。無盡模式會輪替戰場規則，結算可回看這局遇到的規則。[R49 驗證紀錄](docs/CODEX_RESPONSE_CONTENT_R49.md)

R47 讓第十關「時輪工坊」有自己的玩法。工坊菁英出招時會掉下「停擺齒核」，隊長走過去撿起，9 秒內送進基座：近座在隊長這一側，敵群緩速 3 秒；遠座要穿過敵群，敵群緩速 5 秒並受到易傷，還會清掉附近敵彈、全隊傷害 +15% 持續 6 秒，罩到時輪收割者時，它的下一輪彈幕延後 3 秒。沒送到，齒核會過載，打傷旁邊的英雄並四散碎片。收割者半血後也會丟出齒核。這裡的緩速就是遊戲既有的緩速狀態，縫獵協議對它照樣有加成。此輪已發布到網頁版，並隨商店 build 7 送審。[計畫](docs/OPTIM_PLAN_CONTENT_R47.md)、[交付與驗證](docs/CODEX_RESPONSE_CONTENT_R47.md)。

R46 加入十個戰場、二十項遠征任務。從主選單「遠征任務・成就」查看每關調查與通關挑戰，完成後解鎖當地的遠征紀錄，並自動領取一次性殘響。進度採正式出擊的單局最佳表現，種子練習與無盡不列入；獎勵與進度一起存檔，保存失敗可回任務頁重試。此輪已隨 R47 發布到網頁版，並隨商店 build 7 送審。[任務內容與驗證](docs/CODEX_RESPONSE_CONTENT_R46.md)。

內容品質 R4：普通招募、菁英與拾取改收在邊角戰報，保留危險預警；暖金隊長標記與四種戰況地標方便辨位。整備每線五項同屏，可比較實際三人、換下先發、收益代價與共用一格；結算首屏顯示構築、存活及真收益，輸出／支援／紀錄可翻頁。首次免費選擇與第四次正式結算的第二選擇均有可見提示。R4 只有本機提交，尚未發布；[本輪報告與驗證範圍](docs/CODEX_RESPONSE_CONTENT_R4.md)、[最新十五張實拍](docs/content/r4/INDEX.md)。[R3 歷史交付](docs/CODEX_RESPONSE_CONTENT_R3.md) 保留。

內容品質 R2：三關分別面對正面重盾、兩翼包抄與遠射落點。觀察敵況換陣，躲過預警後返位封隙；錯陣反噬，對陣整補並強化反擊。三道封隙分段開啟，擊敗 Boss 仍須完成封隙才能通關。結算顯示隊員貢獻與羈絆收益。本輪只做本機提交，交付與 15 張實拍見 [內容品質 R2 報告](docs/CODEX_RESPONSE_CONTENT_R2.md)。

R43 加入十關、三十枚戰術徽記：走位並練習三種陣形、追獵兩名菁英、擊破 Boss，各可領取一次殘響；集齊一關另有紀錄與全隊傷害成長。手機長按陣形可直接選擇，支援一指移動、一指換陣；32 秒追獵預告與 Boss 半血護衛讓換陣更有時機。[手機內容優化與驗證](docs/CODEX_RESPONSE_R43_MOBILE.md)。

R42 新增**陣形戰術**：戰鬥中按 `Q` 或「陣形」按鈕，即時在楔形突擊、圓陣護衛、散兵游擊之間切換。整支小隊會實際移動到新位置，傷害、受傷、拾取範圍與移動速度跟著改變。四組羈絆各自對應一種陣形，對上時產生共鳴；斥候、補線、守衛、爆破四名英雄的被動也綁定陣形。[陣形戰術說明與驗證](docs/R42_FORMATION_REPORT.md)。

R41 針對手機載入減量，縮小遊戲包、限制手機畫布像素並調整啟動順序；修改、實測與 iPhone 驗證限制見 [手機載入優化紀錄](docs/R41_IPHONE_LOADING.md)。

R40 統一行走、近戰與施法的方向判定：移動面向跟隨操作，成功出手後固定朝向至收招，避免前搖期間換邊。[方向修正與驗證](docs/R40_FACING_ATTACK.md)。

R39 修正手機操作板遮擋戰場：搖桿與斬擊縮至底部角落，召喚與裝備改為小型入口，自動戰鬥開關移至「暫停 → 本局」。[手機版修正與實測](docs/R39_MOBILE_HUD.md)。

新版改為可持續移動的環狀世界，沿路有八處地標，怪群從畫面外持續湧入。裂線起手每輪 12 發，可升到 20 發；近身範圍斬、按住旋斬與四種可抽法術共同清怪。每個戰場除了 Boss，也有六種特殊菁英；金幣可抽技能與永久寵物。擊敗各關 Boss 後仍可進入對應無盡模式。

[直接遊玩](https://mars-tw.github.io/crackveil-vanguard/)；本次擴充見 [R38 發布報告](docs/R38_RELEASE_REPORT.md)，前一版效能回報見 [戰鬥與效能紀錄](docs/R37_COMBAT_PERFORMANCE.md)。

## 線上遊玩

**[立即遊玩 Crackveil Vanguard](https://mars-tw.github.io/crackveil-vanguard/)**

Web 版不需安裝。R41 的 WebAssembly 與遊戲包合計約 56 MiB，行動裝置建議使用橫向畫面。Web 版不提供完整離線遊玩；斷線重新整理會顯示輕量「需要連線」提示，恢復連線後即可重新載入。

## 最新特色

- **跨局起始構築**：十五個互斥節點以先發隊員、真實羈絆及換陣條件改變戰術；楔形較快破正面重盾，圓陣護送以移速和封合速度換另一種處理方式。歌者的實際回復與護衛的實際減傷列入個人貢獻。
- **環狀世界與特殊菁英**：4096 × 3072 的週期世界可以持續往外走；八處地標、環狀主路與中央支路維持方向感。六關沿用不同地景色調，各有召喚、衝鋒、護盾、冰霜、火焰與寶藏菁英。
- **大量火力與金幣召喚**：裂線 12／16／20 發，搭配追蹤飛彈、回旋刃與大範圍旋斬；80 金幣抽當局技能、120 金幣抽永久寵物，重複寵物會升星。商店顯示費用、有效候選機率與保底。
- **動漫戰鬥重製**：26 種動漫角色／魔物姿勢素材；新內容有九組各十六個原創姿勢。魔物放大，手繪地面與地標共同構成戰場。
- **踏進拔刀與持續旋斬**：點按空白鍵或右下「斬」，可在準備動作中向外圈目標踏進，近怪時留在原地；按住持續旋斬，放開回能。斬擊在真正 impact frame 命中，敵人有砍飛與死亡反應。
- **直接進場、快速選卡**：開始出擊直接戰鬥，教學可從暫停重看；種子出擊可選戰術契約。桌機可用 1／2／3 選卡，手機單次點選；HUD 頂欄縮至 58 px，裝備以底部短幅演出。
- **裝備掉落與換裝**：武裝核心、護甲、戰靴三槽，精良／稀有／史詩／傳說四品質。裝備有落地光柱與磁吸拾取，較強自動換上，較弱拆成金幣；菁英必掉稀有以上，Boss 必掉傳說。屬性會實際作用於全隊。
- **群怪收割與多殺**：密集怪群提供貫穿與範圍武器的清怪窗口；方向命中碎光、斬殺短弧與三階多殺演出跟隨真實傷害事件。遠程、衝刺與 Boss 彈幕有起手預警。
- **升級與手機體驗**：卡面顯示數值前後、強化階段和選後進化進度；簡報可直接出擊，無法購買有效商品時延後商亭。手機搖桿、連斬面板與裝備列經實玩修正，主角與隊友加上不同顏色的輪廓。
- **13 位英雄、最多 9 人出擊**：新增星焰槍騎、潮汐魔導與影刃遊俠，擁有貫槍易傷、潮汐緩速回復、返場雙刃及各自進化。
- **真姿勢動畫**：13 位英雄與敵人皆採逐幀姿勢動畫；走路會改變四肢姿勢，攻擊包含預備、命中與收招，傷害鎖定 impact frame，並具受傷與死亡反應。
- **可追溯美術**：R34 使用保留原圖與提示詞的 imagegen 姿勢素材；12 個姿勢欄位排成 27 格播放時序，E 圖三種魔物各有 11 個不同原畫。舊版資產保留作歷史參考。
- **羈絆系統**：特定英雄同隊會啟用燼脈聯爆、縫獵協議、星盾和聲或牧長裂約；成員倒下時即時重算。
- **UI 與跨裝置修復**：桌機、平板與手機版面分級，修正按鈕間距、勾選框、教學／簡報彈窗、升級卡與觸控目標。
- **14 種武器與質變升級**：裂線、星環、雷鏈、飛彈、榴彈、虛空網、裂光、治療和聲、裂隙建構體、貫槍、爆潮與返場雙刃等玩法。
- **十關世界地圖**：原本六關之外，新增曜砂王陵、珊潮遺都、月華靈森與時輪工坊。選關分為裂帷群島與遠征新境；新境有新物種、四位守關者與對應無盡模式。
- **可重現流程**：支援 run seed、成就、殘響升級、音量、UI scale、高對比與搖桿設定。

## 畫面

![R38 曜砂王陵的新物種與戰鬥，真正 Chrome 操作](docs/evidence/r38/playtest/dunes.png)

## 操作

### 桌機

| 操作 | 按鍵 |
| --- | --- |
| 移動 | `WASD` 或方向鍵 |
| 隊長技 | 點按 `Space` 拔刀；按住持續旋斬 |
| 切換陣形 | `Q` 或「陣形」按鈕（楔形 → 圓陣 → 散兵，冷卻 4 秒） |
| 金幣召喚 | `B` 或左下「召喚」 |
| 暫停／繼續 | `P` 或 `Esc` |
| 攻擊 | 自動鎖定最近敵人 |
| 選單與升級卡 | 滑鼠點擊 |

### 手機／平板

- 左下虛擬搖桿移動。
- 右下「旋斬」按鈕：點按拔刀，按住持續旋斬。
- 「旋斬」上方的「陣形」按鈕：點按依序換陣，長按 0.35 秒直接選擇；冷卻時保留目前陣形與秒數，可取消直選。
- 下方「召喚」抽技能／寵物，「裝備」查看本局裝備與效果。手機預設自動選升級與能量旋斬，可從「暫停 → 本局」切換手動。平板保留手動選卡與較大的作戰視野。
- 右上按鈕暫停；選單、契約與升級卡直接觸控。
- 武器會自動攻擊，不需要額外瞄準按鈕。

## 技術棧

- Godot 4.7 stable、GDScript、2D `gl_compatibility` renderer。
- HTML5 / WebAssembly 單執行緒匯出，部署至 GitHub Pages。
- Python 3、fontTools、Pillow：字型子集與美術驗證工具。
- GitHub Actions：重建字型、執行素材檢查、匯出並部署 Web build。

## 本地開發

需求：Godot **4.7 stable**、Python 3.10+。clone 後在 repo 根目錄執行：

```powershell
$godot = "C:\path\to\Godot_v4.7-stable_win64_console.exe"
& $godot --editor --path .
```

也可直接用 Godot Editor 開啟 `project.godot`，按 `F5` 從主選單開始。主要目錄：

```text
assets/       遊戲美術、音效與內嵌字型
resources/    Hero、Squad、Weapon 資料資源
scenes/       遊戲、UI 與 regression 場景
scripts/      GDScript runtime 與驗證腳本
tools/        字型／素材建置與檢查工具
docs/         設計、稽核報告與證據圖
```

### 重建繁中字型子集

```powershell
python -m pip install fonttools pillow
python tools/build_font_subset.py
```

腳本會下載 pinned 的 Noto Sans CJK TC Regular 與 `3000-traditional-hanzi` 安全集，掃描 runtime 文字，再重建 `assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf`。來源與授權見 [CREDITS.md](CREDITS.md)，完整策略見 [docs/WEB_EXPORT.md](docs/WEB_EXPORT.md)。

### 執行 regression tests

```powershell
& $godot --headless --fixed-fps 60 --path . res://scenes/debug/R14RegressionTest.tscn
& $godot --headless --fixed-fps 60 --path . res://scenes/debug/R29MenuModalTest.tscn
& $godot --headless --fixed-fps 60 --path . res://scenes/debug/R30PlaytestFixTest.tscn
& $godot --headless --fixed-fps 60 --path . res://scenes/debug/R31EndgameGate.tscn -- --qa-endgame=r31
& $godot --headless --fixed-fps 60 --path . res://scenes/debug/TrueAnimationRegressionTest.tscn
& $godot --headless --fixed-fps 60 --path . res://scenes/debug/R25ParallaxRegressionTest.tscn
& $godot --headless --fixed-fps 60 --path . res://scenes/debug/PoolContractTest.tscn
& $godot --headless --fixed-fps 60 --path . res://scenes/debug/GameplayCapTest.tscn
& $godot --headless --fixed-fps 60 --path . res://scenes/debug/SquadSmokeTest.tscn
& $godot --headless --fixed-fps 60 --path . res://scenes/debug/WeaponSmokeTest.tscn
& $godot --headless --fixed-fps 60 --path . res://scenes/debug/EnemyArtRegressionTest.tscn
& $godot --headless --fixed-fps 60 --path . res://scenes/debug/CombatR32RegressionTest.tscn
& $godot --headless --fixed-fps 60 --path . res://scenes/debug/R32LootTest.tscn
& $godot --headless --fixed-fps 60 --path . res://scenes/debug/R32ExperienceTest.tscn
& $godot --headless --fixed-fps 60 --path . res://scenes/debug/ReviewR32IntegrationTest.tscn
& $godot --headless --fixed-fps 60 --path . res://scenes/debug/SpawnDensityR32Test.tscn
```

R14、R31 Endgame 與 TrueAnimation 是核心回歸門檻；其餘場景覆蓋選單模態、真人試玩修正、pool、cap、小隊、武器與敵人美術契約。R31 hook 還要求 debug build 與命令列 user arg，Web release preset 會排除 `scripts/debug/**`、`scenes/debug/**`。成功時各場景以 exit code 0 結束，並輸出對應 `*_PASS` 標記。

R32 新增戰鬥、掉裝、整合、獨立覆核與敵潮密度五組門檻。驗收也檢查 log 不含 `SCRIPT ERROR`，不能只看 exit code 或 PASS 文字。載入錯誤與重試可用 `node tools/test_r32_loading_recovery.mjs` 驗證。

## Web 匯出

先安裝 Godot 4.7 官方 export templates，再執行：

```powershell
New-Item -ItemType Directory -Force -Path export/web | Out-Null
& $godot --headless --path . --export-release "Web" "export/web/index.html"
Copy-Item assets/art/cover.png export/web/cover.png
python -m http.server 8067 --directory export/web
```

開啟 `http://127.0.0.1:8067/` 驗證。`export/`、`.wasm`、`.pck` 與產生的 JavaScript 不入庫；`main` 分支由 [Deploy Web workflow](.github/workflows/deploy-web.yml) 自動匯出至 GitHub Pages。更完整的設定與故障排除見 [docs/WEB_EXPORT.md](docs/WEB_EXPORT.md)。

## 授權與 Credits

- 專案程式與專案自有內容採 [MIT License](LICENSE)，版權人為 mars-tw。
- 第三方字型、字集與 CC0／MIT 素材的來源、授權及用途見 [CREDITS.md](CREDITS.md)。
- 逐檔衍生素材與 SHA-256 紀錄見 [assets/CREDITS.md](assets/CREDITS.md)。
- 宣傳素材與簡介見 [PRESSKIT.md](PRESSKIT.md)。
## R37 更新

地面加入較暗的野地、暖色環道與路肩，八處地標移出主要通路。魔物攻擊的危險邊界與方向更清楚；傷害文字保留描邊，減少重複文字節點、字體排版與空場查詢。觸控按鈕、搖桿及裝備列在手機與平板橫、直向皆保留間距。

未錄影的 Chrome 實玩中，桌機 30 秒與手機尺寸 45 秒的 FPS 中位數均為 60；這是指定硬體、種子及觸控模擬的結果，實體行動裝置仍需個別驗證。完整數據、候選版本雜湊與限制見發布報告。
