智椅工坊 v4｜訪客同步修正

這版修正錯誤提示「Supabase 尚未開放訪客（anon）寫入權限」。
原因：上一版只把訪客標記存在 localStorage，沒有真正向 Supabase Anonymous Auth 取得 access token，REST 請求因此使用 publishable key 的 anon 角色，RLS 會拒絕。

部署步驟：
1. 備份 Main GitHub Repository。
2. Supabase Dashboard → Authentication → Sign In / Providers，啟用 Anonymous Sign-Ins。
3. Supabase SQL Editor 執行 guest_auth_rls_fix.sql。
4. 將本包所有檔案上傳至 Main GitHub Repository 根目錄，覆蓋舊版同名檔案。
5. 開啟 Main 網頁，選「作業員模式進入」或「直接掃碼／計時」。新版會建立 Supabase 訪客 UUID，之後以該 UUID 的 authenticated JWT 存取自己的資料。
6. 訪客模式先測試分站看板是否能讀取，再測試一筆計時紀錄是否能寫入。

安全注意：
- 不要授予 PostgreSQL anon role 對業務資料表的公開 INSERT/UPDATE/DELETE 權限。
- Supabase Anonymous Auth 的資料庫角色是 authenticated；RLS 使用 owner = auth.uid() 限制只能存取自己的資料。
- 匿名訪客不能使用資料中心管理功能，也不能直接刪除紀錄。
- 兩支手機的匿名登入會產生不同 UUID，不能互相同步雙鏡頭 Session。雙手機自動模式仍需兩台登入同一個一般帳號；訪客可使用按鈕／QR 相容模式。
- 訪客 UUID 與瀏覽器裝置綁定；清除網站資料、登出或換裝置後，通常無法取回原訪客身分。訪客資料不會自動併入 Gmail 帳號。

本包未連接使用者的 Supabase 專案進行端到端實測。執行 SQL 前請先備份；若 SQL 因缺少 owner 欄位停止，請提供錯誤訊息，不要改成 anon 公開寫入。
