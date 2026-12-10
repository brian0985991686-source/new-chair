智椅工坊 Main 主系統｜獨立部署

1. 將本資料夾全部檔案上傳到原本的 Main GitHub Repository。
2. GitHub Pages 維持原本設定。
3. Data Center 新網站部署完成後，打開 index.html，搜尋 DATA_CENTER_URL，將預設文字替換成新的 Data Center 網址。
4. Main 已移除「每站閒置功率」與「電力排碳係數」及其耗電碳排計算；保留不良品材料碳排、CT 門檻、工站監控等原功能。
5. Supabase 專案與 Publishable Key 沿用原設定。


【資料中心 404 修正】
- 本版已新增 datacenter.html，與 Main 的資料中心連結檔名一致。
- 請將資料夾內所有檔案（包含 datacenter.html）放在 GitHub Repository 根目錄，不要只上傳 index.html。
- 資料中心返回主系統連結已設定為 ./index.html。
- 若你使用獨立的 Data Center Repository，請改用該站的完整 GitHub Pages URL 作為 Main 的資料中心連結。


【資料中心 404 修正】
- 主程式資料中心按鈕現在會讀取 DATA_CENTER_URL 設定。
- 預設值為 data_center_ui_redesign.html；該檔案已包含在本 ZIP。
- 上傳時請將本資料夾內所有檔案放在 Main GitHub Repository 根目錄，不要只上傳 index.html。
- 若你已另外部署具備刪除功能的 Data Center v5，請將 index.html 的 DATA_CENTER_URL 改成該 Data Center 的完整 GitHub Pages 網址；按鈕會依設定開啟外部頁面。
- 目前 ZIP 內附的 data_center_ui_redesign.html 是唯讀資料中心，不包含資料刪除按鈕。
