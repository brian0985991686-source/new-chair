智椅工坊｜訪客模式更新包

主系統：
- index.html 已加入「以訪客身分進入」。
- Gmail 登入與註冊流程保留。
- 訪客透過 Supabase Anonymous Auth 建立獨立 UUID。
- 訪客顯示為「訪客模式」，不會填入或記錄 Gmail。
- 訪客仍使用既有 authenticated RLS（owner = auth.uid()）保存自己的 event、station_wip、station_flow、user_settings、sim_result、flow_share、sim_bom 和 vision Storage 檔案。
- 原本其他 HTML、JS 和頁面檔案不變。

部署步驟：
1. 備份現有 GitHub Repository。
2. 用本 ZIP 的 index.html 覆蓋主系統 Repository 的 index.html；其餘檔案照常保留。
3. Supabase Dashboard -> Authentication -> Sign In / Providers，啟用 Anonymous Sign-Ins。
4. 不要授予 PostgreSQL anon role 對生產資料表的公開 INSERT 權限。Supabase Anonymous Auth 使用 authenticated role，套用 owner = auth.uid() 的 RLS 政策。
5. 想讓 Data Center 顯示「訪客模式」及 GUEST，請在 Supabase SQL Editor 執行 guest_mode_data_center_patch.sql。
6. 部署後用無登入瀏覽器測試：主系統登入頁 -> 以訪客身分進入 -> 計時完工 -> Data Center 查看 event。

注意：
- 訪客 UUID 由 Supabase Auth 建立，清除瀏覽器資料、換裝置或登出後通常無法用 Gmail 找回原訪客身分；請勿把訪客模式當成可跨裝置登入的永久帳號。
- 本包尚未連上使用者的 Supabase 專案進行端到端實測。需在啟用 Anonymous Sign-Ins 後實測一次。
- 所有原本頁面程式檔案都保留；沒有執行 DROP TABLE 或刪除資料的 SQL。
