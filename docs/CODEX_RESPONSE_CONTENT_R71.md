# R71 多地圖專屬背景音樂、獨立音樂／音效開關與抽卡召喚動畫（`1.0.0-content-r71`）

## 新增內容
1. **多地圖專屬無縫循環背景音樂（`scripts/autoload/audio_manager.gd`）**
   - 依當前地圖與模式自動切換專屬配樂：`bgm_grove`（翠晶花園／月華靈森）、`bgm_forge`（緋星熔庭／時輪工坊）、`bgm_storm`（雷霆浮島／星霜聖域）、`bgm_ruins`（曜砂王陵／珊潮遺都）、`bgm_boss`（世界王／高塔／秘境試煉／詞條裂隙），加上預設 `r42_battle_loop.ogg`，共 6 首戰鬥配樂無縫淡入切換。
2. **獨立「背景音樂」／「戰鬥音效」開關與抽卡專屬音效**
   - `AudioManager` 新增 `music_enabled` 與 `sfx_enabled` 獨立持久化設定，並於局內暫停選單「設定」頁新增 **背景音樂** 與 **戰鬥音效** 獨立勾選開關（`scripts/ui/hud.gd`）。
   - 新增 4 組抽卡專屬音效：`gacha_roll`（召喚陣蓄力）、`gacha_ssr`（SSR 金光降臨和弦）、`gacha_sr`（SR 紫光和弦）、`gacha_open`（翻卡水晶聲）。
3. **抽卡召喚動畫演出（`scripts/ui/gacha_reveal_overlay.gd`）**
   - 單抽／十連抽即時彈出全安全區召喚陣動畫：依最高稀有度展現 **SSR 金光／SR 紫光／R 藍光** 爆發與逐張彈出翻卡，並提供一鍵 **「跳過動畫」／「收下全部」**，主選單與局內村莊抽屜皆支援。

## 驗證
- `content_r71_bgm_gacha_anim_test.gd`（21/21 PASS）
- `content_r70`、`content_r68`、`content_r52_seal` 與 `tools/build_font_subset.py`（`1,549,060 bytes`）全數 PASS
