# saves editor（原生 SwiftUI iOS 版）

專為 iPhone / iPad（iOS 16.0 以上）打造的原生 SwiftUI《貓咪大戰爭》繁體中文存檔編輯器，零外部套件依賴，直接在裝置本機離線解析／寫回 `SAVE_DATA`，並支援透過官方轉移碼伺服器直接收發存檔。

## 特色
- **原生 SwiftUI 介面（繁體中文）**：支援深淺色自動切換、工作階段管理與最多 50 步復原／重做。
- **無多餘元素**：名稱為 `saves editor`，無贊助橫幅、無「關於 BCSFE Android」按鈕。
- **兩種存檔進出方式**：
  1. **轉移碼／認證碼直接收發**（支援台版／日版／美版／韓版，含建立替代帳號與同步託管道具）。
  2. **「檔案」App 匯入與匯出 `SAVE_DATA`**（支援離線編輯與備份）。
- **完整編輯項目**：貓罐頭、XP、各類轉蛋券與白金碎片、NP、統率力、戰鬥道具／貓眼石／貓薄荷與獸石／喵力達／城堡素材、892 隻台版貓咪搜尋／單隻與批次升級／三四階形態、主線 9 章與全金寶物／魔界篇、基礎升級、城堡開發隊工程師與貓咪砲滿級、加碼多多／神社經驗、轉蛋種子。

## 如何用 GitHub Actions 自動編譯 `.ipa`（Windows 免 Mac）
由於 Windows 本機沒有 Xcode，專案已內附 [`.github/workflows/build-ipa.yml`](.github/workflows/build-ipa.yml)：
1. 在 GitHub 建立一個新的 Repository（公開或私人皆可）。
2. 將整個 `saves-editor-ios` 資料夾內的檔案（含 `.github` 資料夾）推送到該 Repository。
3. 到 GitHub 頁面點選 **Actions → Build iOS IPA**（推送後會自動觸發，也可手動點 **Run workflow**）。
4. 建置完成後，在該次 Workflow 最下方的 **Artifacts** 下載 `saves_editor_ios`（內含未簽章的 `saves_editor_ios.ipa`）。

## 安裝到 iPhone
- **TrollStore（巨魔）**：直接把 `saves_editor_ios.ipa` 分享給 TrollStore 安裝（永久有效、免 7 天重簽）。
- **AltStore / SideStore / Sideloadly**：匯入 `saves_editor_ios.ipa` 使用你的 Apple ID 簽章安裝即可。
