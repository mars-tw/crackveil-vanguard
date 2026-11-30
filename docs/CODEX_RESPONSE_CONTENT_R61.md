# Crackveil Vanguard — R61 機率調爽、新手百抽與長線/教學任務總結 (`0.90.0-content-r61`)

## 本次四大更新

1. **抽卡機率大幅調爽（[gacha_catalog.gd](file:///C:/Users/digimkt/Desktop/遊戲/rift-survivors/scripts/services/gacha_catalog.gd)）**
   - 機率提升：**SSR 6%**（原 2% → ×3 倍）／**SR 20%**（原 10% → ×2 倍）／**R 34%**／**N 40%**。
   - 保底縮短：**5 抽必出 SR 以上**（原 10 抽）、**15 抽必出 SSR**（原 30 抽），100 抽至少保底 6 件以上 SSR！
2. **新手登入百抽大禮包（[quest_campaign_catalog.gd](file:///C:/Users/digimkt/Desktop/遊戲/rift-survivors/scripts/services/quest_campaign_catalog.gd)）**
   - 進入「地宮祈願」大廳頂部即顯示金色「新手登入大禮包・全卡池免費 100 抽」橫幅，一鍵領取 **100 張裂隙契約券＋1,000 殘響＋10 顆鍛造核心**（限領 1 次，存檔持久化）。
3. **5 步新手教學引導任務線**
   - 依序引導：領百抽禮包 → 10 次裂隙祈願 → 聖物精煉 1 次 → 通關地宮或高塔 1 層 → 完成 1 場世界王討伐，全程額外發放 +2,800 殘響、+60 張契約券、+27 顆鍛造核心。
4. **6 項長線終局里程碑任務**
   - 跨輪不重置的長期大目標：累計 100 抽／300 抽、裂隙高塔 10 層／30 層、英雄突破 Lv.5、世界王討伐 5 場，全部完成最高發放 +25,000 殘響、+260 張契約券、+170 顆鍛造核心！

## 驗證結果

- `build_font_subset.py`：PASS（1,546,776 bytes）
- `content_r61_newbie_quests_test.gd`（16/16 PASS，實測 100 抽必出 ≥6 件 SSR）、`R60`（19/19）、`R59`（14/14）、`R58`（28/28）、`R57`（36/36）、`R56`（28/28）、`R52_SEAL`（98/98）、`R54`/`R55`/`R14`/`R29`/`R39`/`R44`/`ContentR4` 與全資產／Web 門檻：**全數 PASS，0 錯誤**。
