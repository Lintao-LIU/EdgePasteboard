# Edge Pasteboard v1.0.0

[简体中文](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.0.md) | [English](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.0.en.md) | [繁體中文（香港）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.0.zh-HK.md) | [繁體中文（台灣）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.0.zh-TW.md)

這是 Edge Pasteboard 的第一個公開發行版本。它是一款原生、輕量的 macOS 剪貼簿歷史
記錄工具：只保留這台 Mac 最近複製過的內容，快速叫出，方便用鍵盤操作，而且不要求登入。

## 本次發行

- 支援文字、程式碼、連結、圖片與檔案歷史記錄，並自動辨識內容類型。
- 從螢幕邊緣叫出面板，支援搜尋、類型篩選、鍵盤選擇、釘選和歷史記錄保留策略。
- 可選自動貼上、登入時啟動、暫停記錄、本機圖片儲存與自動清理。
- 選單列使用原生 macOS Liquid Glass，並完整支援簡體中文、English、繁體中文（香港）與繁體中文（台灣）。
- 透過 Gitee Release 手動檢查更新，經 EdDSA 驗證後由 Sparkle 安裝。

## 下載

首次安裝請在本 Release 的 Assets 下載：

- `EdgePasteboard-1.0.0-macOS.dmg`
- `EdgePasteboard-1.0.0-macOS.dmg.sha256`

將兩個檔案放在同一個資料夾後，可以在「終端機」驗證安裝檔是否完整：

```bash
shasum -a 256 -c EdgePasteboard-1.0.0-macOS.dmg.sha256
```

`EdgePasteboard-1.0.0-macOS.zip` 與對應的 `.sha256` 供 App 內更新使用，一般安裝
不需要手動下載或解壓縮。

## 安裝與升級

首次安裝時打開 DMG，將 App 拖入「應用程式」資料夾。如果已安裝 v0.2.2，可以從
選單列選擇「檢查更新…」。確認後，Sparkle 會完成下載、取代及重新啟動，剪貼簿
歷史記錄與設定會保持不變。

目前安裝檔尚未經過 Apple Developer ID 簽署及公證。第一次打開時請在 App 上按右鍵
並選擇「打開」；如果仍然被阻擋，請到「系統設定 > 隱私權與安全性」選擇仍要打開。

測試版使用 ad-hoc 簽署，更新後 macOS 仍可能要求重新授予剪貼簿或輔助使用權限。
如果無法使用自動貼上，請在「系統設定 > 隱私權與安全性 > 輔助使用」刪除舊記錄，
再重新加入 `/Applications/EdgePasteboard.app` 並開啟權限。

## 系統需求

- macOS 14 或以上版本
- macOS 26 使用系統原生 Liquid Glass；較早系統使用對應版本的原生選單樣式

問題和建議可以提交到
[GitHub Issues](https://github.com/Lintao-LIU/EdgePasteboard/issues) 或
[Gitee Issues](https://gitee.com/beyondego/EdgePasteboard/issues)。
