# Edge Pasteboard v0.2.0

[简体中文](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.0.md) | [English](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.0.en.md) | [繁體中文（香港）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.0.zh-HK.md) | [繁體中文（台灣）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.0.zh-TW.md)

這個版本讓 Edge Pasteboard 的整個介面都可以使用你熟悉的語言。選單、首次使用
指南、剪貼簿面板、搜尋篩選、時間及數量說明、權限提示和錯誤訊息都已完成本地化。

## 今次更新

- 新增簡體中文、English、繁體中文（香港）和繁體中文（台灣）四種完整介面語言。
- 跟隨 macOS 的系統語言或個別應用程式語言設定；不支援的語言會預設改用簡體中文。
- README 及更新記錄亦提供四種語言版本，可從文件頂部直接切換。
- 「檢查更新…」及相關提示已完成本地化，仍然只會在使用者主動操作時連線至 Gitee。
- 更新檔案繼續使用 EdDSA 驗證並由 Sparkle 安裝，不會在背景檢查或靜默更新。

## 下載

首次安裝請在本 Release 的 Assets 下載：

- `EdgePasteboard-0.2.0-macOS.dmg`
- `EdgePasteboard-0.2.0-macOS.dmg.sha256`

將兩個檔案放在同一資料夾後，可以在「終端機」驗證安裝檔是否完整：

```bash
shasum -a 256 -c EdgePasteboard-0.2.0-macOS.dmg.sha256
```

`EdgePasteboard-0.2.0-macOS.zip` 供應用程式內更新使用，普通安裝無須手動下載或解壓。

## 安裝與升級

首次安裝時開啟 DMG，將應用程式拖入「應用程式」資料夾。如果已安裝 v0.1.4，
可以從選單列選擇「檢查更新…」。確認後，Sparkle 會完成下載、替換及重新啟動，
剪貼簿記錄和設定會保持不變。

v0.1.3 及更早版本尚未加入應用程式內更新功能，需要從本 Release 手動下載 DMG
並覆蓋舊版本。

現時提供的是未經 Apple Developer ID 簽署及公證的公開測試版本。第一次開啟時請
在應用程式上按右鍵並選擇「開啟」；如果仍然被阻擋，請到「系統設定 > 私隱與保安」
選擇仍要開啟。

測試版本使用 ad-hoc 簽署，更新後 macOS 仍可能要求重新授予剪貼簿或輔助使用權限。
如果無法使用自動貼上，請在「系統設定 > 私隱與保安 > 輔助使用」刪除舊記錄，
再重新加入 `/Applications/EdgePasteboard.app` 並開啟權限。

## 系統要求

- macOS 14 或以上版本
- 原生 Liquid Glass 需要 macOS 26；較早系統會自動使用系統模糊材質

問題和建議可以直接提交到
[Gitee Issues](https://gitee.com/beyondego/EdgePasteboard/issues)。
