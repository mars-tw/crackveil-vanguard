# 裂隙先鋒連線服務

- 遊戲用的 Worker 為 crackveil-live。D1 資料庫名稱為 crackveil-live-v1。沿用 SQLite Durable Object 類別 BattleRoom 與 ROOMS 綁定。請勿對舊專案或同帳號其他 Worker 執行覆蓋式上傳。
- prepare.mjs 從本專案挑出六份既有圖像與必要網頁，組成可部署目錄。設定環境變數 RIFT_D1_ID 後，執行 node cloud/prepare.mjs 加上全新的暫存資料夾路徑。使用該目錄的 wrangler.json。準備步驟不部署，不會讀取 API 金鑰。正式資料庫已套用 schema.sql。版本變更先檢查現況再追加遷移。
- /health 提供協定與版本。HTTPS API 為 /v1/enroll、/v1/me、/v1/progress、/v1/guild/{create,join,leave,rotate}、/v1/board/{duo,duel,raid,guild} 及 /v1/rooms/{create,join}。登入由匿名代號金鑰驗證，入房取得短效單次通行票，WebSocket 使用 rift-v1。邀請碼不含登入金鑰。
- 檢查預設採隔離環境。以本機 D1 套用 schema.sql、啟動 Wrangler 本機服務後，執行 node cloud/check.mjs 加本機網址與一個全新的私有暫存檔路徑。Node 24 測試會建立四個測試身分和模擬世界王傷害。勿將這個四人合成測試指向正式資料庫。Godot 的 content_r98_live_test.tscn 則使用兩個獨立測試身分驗證合作服務，需明確提供 --online-test 才連線。
- 本機離線存檔、廣告收益及抽卡庫存都不作為線上計分來源。每局組合鍵限制每一位玩家只能記入一次。D1 每日排程清理個人紀錄。工作階段靠房間狀態和鬧鐘處理逾時，沒有常駐渲染程序。
- 部署後驗證 /health、房號開局、雙方結算、刪除代號及週榜，保留不含身分資料的數量。避免記錄請求標頭與原始通行票。多人連線採房號邀請，公開競技活動前仍需依負載和濫用行為調整限流。
