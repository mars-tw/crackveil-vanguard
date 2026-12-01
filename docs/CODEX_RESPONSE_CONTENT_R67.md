# R67 特殊關卡大擴充（四大秘境試煉＋2 隻終局世界王）與專屬王武／秘寶掉落系統（`0.96.0-content-r67`）

## 新增內容
1. **12 件特殊關卡專屬掉落戰利品（抽卡池抽不到・永久被動生效＋重複掉落自動升星 Lv.1→5）**
   - `scripts/services/special_drop_catalog.gd`：
     - **5 件世界王專屬王武／王冠**：深淵蝕龍牙、熔核巨像心、虛空星王杖、雷霆龍皇冠、終極星神刃（討伐世界王必掉，S 級評分一次 +2 星）。
     - **4 件秘境試煉專屬秘寶**：曜砂古印、深潮靈珠、萬花靈核、時輪聖齒。
     - **3 件地宮／高塔里程碑專屬掉落**：地宮王座徽記（地宮 3F）、高塔中層星印（高塔 15F）、高塔制霸王冠（高塔 30F）。
2. **新增 2 隻高階終局世界王（世界王 3 → 5 隻）**
   - `scripts/services/world_boss_catalog.gd`：新增 Tier 4 **「雷霆龍皇・索爾」**（`storm` 地圖）與 Tier 5 **「終極星神・克羅諾斯」**（`veil` 地圖，5.5× 血量終極王）。
3. **新增四大秘境試煉特殊關卡**
   - `scripts/services/special_trial_catalog.gd`：曜砂王陵秘境（`dunes`）、珊潮遺都秘境（`tide`）、月華靈森秘境（`bloom`）、時輪工坊秘境（`forge`），完整串接 `game_manager.gd`、`hud.gd`、`main_menu.gd` 與 `realm_hub_board.gd`，首通享 1.4× 殘響＋加碼抽卡券＋必掉專屬秘寶！
4. **每日詞條裂隙地圖修正**：將 `daily_rift_catalog.gd` 4 個詞條裂隙精準對應至 `moon`、`storm`、`frost`、`forge` 四張實戰地圖。

## 驗證
- `content_r67_boss_drops_trials_test.gd`（PASS）
- `content_r52_seal` ＋ `content_r56`～`content_r66` 全套回歸測試 PASS
- `tools/build_font_subset.py` PASS（低於 1.55 MB 上限）
