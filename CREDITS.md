# 裂隙先鋒素材與授權

遊戲程式與專案自有內容採用 [MIT 授權](LICENSE)。第三方素材和套件依各自的授權條款使用。

## 遊戲畫面與聲音

封面沿用遊戲開場圖。介紹頁的五張手機畫面取自 1.2.10。角色、場景、寵物、守靈、機關、圖示及部分特效使用生成式 AI 製作，再整理成遊戲需要的圖集。戰鬥循環配樂由生成式 AI 製作，經剪輯、交叉淡化及音量調整。重擊音效以程式合成。

## 引擎與廣告套件

- [Godot Engine](https://godotengine.org/license/) 採 MIT 授權，另見[引擎使用的第三方元件](https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt)。
- [Poing Studios 的 Godot AdMob 外掛](https://github.com/poingstudios/godot-admob-plugin) 5.1.0 採 [MIT 授權](addons/admob/LICENSE)。本專案調整了一則編輯器提示。
- Google Mobile Ads 與 User Messaging Platform 由建置工具另外取得，依 Google 的 SDK 條款使用。

## 字型、字集與素材來源

| 項目 | 來源 | 授權 | 專案用途 |
| --- | --- | --- | --- |
| Noto Sans CJK TC Regular（Sans 2.004） | [notofonts/noto-cjk](https://github.com/notofonts/noto-cjk/tree/Sans2.004/Sans/OTF/TraditionalChinese) | [SIL Open Font License 1.1](assets/fonts/OFL.txt) | 經 fontTools 子集化為 `assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf`，供所有繁中 UI 使用。 |
| 3000+ traditional hanzi | [agj/3000-traditional-hanzi `notes.tsv`，pinned commit `855200d`](https://github.com/agj/3000-traditional-hanzi/blob/855200d72670b8053096b6d706906d2cad265dbe/output/notes.tsv) | [MIT](https://github.com/agj/3000-traditional-hanzi/blob/855200d72670b8053096b6d706906d2cad265dbe/LICENSE) | 製作字型時取前 2,800 字作繁中字型安全集；輸出字集記錄於 `.chars.txt`。 |
| pixel-idle-farm-skill | [mars-tw/pixel-idle-farm-skill](https://github.com/mars-tw/pixel-idle-farm-skill) | [MIT](https://github.com/mars-tw/pixel-idle-farm-skill/blob/main/LICENSE) | 廢土農野 地面與部分農場擺飾 經裁切／改色後置於 `assets/art/decor/`。 |
| Kenney Particle Pack | [Kenney Particle Pack](https://kenney.nl/assets/particle-pack) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 12 張火焰、電弧、煙環、光斑與衝擊波來源圖，裁切並調色為 `assets/vfx/kenney_particle/`。 |
| Kenney Impact Sounds | [Kenney Impact Sounds](https://kenney.nl/assets/impact-sounds) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `hit.wav`、`kill_thump.wav`。 |
| Kenney Sci-Fi Sounds | [Kenney Sci-Fi Sounds](https://kenney.nl/assets/sci-fi-sounds) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `explosion.wav`、`fire.wav`。 |
| Kenney Digital Audio | [Kenney Digital Audio](https://kenney.nl/assets/digital-audio) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `pickup.wav`、`upgrade.wav`。 |
| Kenney UI Pack | [Kenney UI Pack](https://kenney.nl/assets/ui-pack) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 僅使用 `tap-b.ogg` 衍生的 `ui_click.wav`；未散布該包 UI 圖像。 |
| Top Down Cultist Creature（Sean Noonan） | [OpenGameArt](https://opengameart.org/content/top-down-cultist-creature) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `enemy_grunt.png` 與對應逐幀姿勢的來源。 |
| Top Down Tentacle Creature（Sean Noonan） | [OpenGameArt](https://opengameart.org/content/top-down-tentacle-creature) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `enemy_tank.png`、`enemy_boss.png` 與對應逐幀姿勢的來源。 |
| Animated Walk-Cycle Monsters + Hijabi from Eman Quest（Night Blade） | [OpenGameArt](https://opengameart.org/content/animated-walk-cycle-monsters-hijabi-from-eman-quest) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | `enemy_fast.png`、三種 elite 敵人與對應逐幀姿勢的來源。 |
