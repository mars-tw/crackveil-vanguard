# 裂隙先鋒即時連線服務 R99

iOS 1.2.3 的「真人連線」和[網頁戰場](https://crackveil-live.digimkt.workers.dev/)使用同一個 Worker。App 內由 Godot 繪製角色和操控介面，網頁只提供戰場。完整存檔在 App 內管理。

## 房間與戰鬥

- GET /health 回傳版本 R99、協定 2。HTTPS 沿用 /v1/enroll、/v1/me、/v1/progress、/v1/guild/{create,join,leave,rotate}、/v1/board/{duo,duel,raid,guild} 和 /v1/rooms/{create,join}。
- 房號可分享給隊友。入房票只能使用一次，30 秒失效。WebSocket /play/{code} 協商 rift-v1 和單次票。兩人可打三波怪或即時對戰，世界王支援 2 到 4 人。隊員斷線後以同一身分重新加入原房。
- BattleRoom 每 50 毫秒計算移動、技能冷卻、敵人、命中和結算，每秒約推送 10 次狀態。裝置只上傳方向、技能和序號。失聯 450 毫秒停止走位。單機裝備、抽卡與廣告收益不影響對戰。D1 以戰鬥和玩家的組合鍵防止重複計分。週榜及世界王日期採台灣時間。

## 跨裝置存檔

1. 原裝置進入「真人連線」的「存檔與戰績」，按「上傳本機」，成功後按「產生新裝置配對碼」。
2. 新裝置在連線入口選「新裝置　輸入配對碼」。24 碼只用一次，10 分鐘到期。前往「存檔與戰績」確認「下載雲端」會取代本機進度，再開啟自動同步。保留原裝置到新裝置確認讀檔完成。
3. 同步範圍為已落盤的單機進度和設定。即時房間、未寫入的操作與登入金鑰不在快照中。兩台離線改過時，先確認要保留哪台的進度。沒有合併兩筆貨幣或道具的功能。

GET /v2/head 讀版本，GET 和 POST /v2/save 讀寫加密快照。每次寫入帶上基礎版本，碰到較新資料會收到 409。保留最新三版。POST 和 DELETE /v2/pair 建立與取消配對，POST /v2/pair/claim 領取一次性授權，POST /v2/revoke 撤銷副裝置。主裝置可刪除線上資料。不得記錄配對碼、金鑰、通行票與完整請求標頭。

## 部署及驗證

- Worker 名稱為 crackveil-live。D1 名稱為 crackveil-live-v1，ROOMS 綁定 SQLite Durable Object 類別 BattleRoom。變更既有資料庫前比對 schema.sql，僅追加必要遷移。
- 設定 RIFT_D1_ID 後，執行 `node cloud/prepare.mjs <新的暫存目錄>`。該目錄含 wrangler.json、服務程式、政策、支援網頁、六張圖案、角色圖集與三份地形。準備過程不會部署。
- 在隔離的本機 D1 套用 schema.sql，啟動本機 Worker。以 Node 24 執行 `node cloud/check.mjs http://127.0.0.1:埠號`。測試會檢查三種戰鬥、斷線重入、四個榜、配對、存檔衝突與撤銷。測試只接受回送位址。
- 發布後確認 /health、政策與支援頁。用自建測試身分驗證實機和隊友的同局資料。測完刪除測試身分，只保存去識別化的結果。
