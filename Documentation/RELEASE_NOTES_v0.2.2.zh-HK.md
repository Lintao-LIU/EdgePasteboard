# Edge Pasteboard v0.2.2

[简体中文](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.2.md) | [English](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.2.en.md) | [繁體中文（香港）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.2.zh-HK.md) | [繁體中文（台灣）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.2.zh-TW.md)

這個版本重新整理了選單列，令 Edge Pasteboard 更像一款原生 macOS 工具：保留
系統 Liquid Glass，同時減少重複文字，讓常用設定更容易找到和確認。

## 今次更新

- 選單列繼續使用 macOS 原生 Liquid Glass，自動配合深淺色、降低透明度及增強對比度設定。
- 選單按主要操作、偏好設定及協助重新分組，常用功能更容易找到。
- 「記錄剪貼簿歷史」、自動貼上、操作音效及登入時啟動使用固定標題，由系統勾選顯示目前狀態。
- 「清除記錄…」移至「歷史記錄」子選單，不再與協助及更新操作混在一起。
- 每次開啟選單時都會重新檢查權限、登入時啟動及其他動態狀態。
- 語言、停靠位置、記錄保留時間及數量限制使用系統單選方式，目前選項更清楚。

## 下載

首次安裝請在本 Release 的 Assets 下載：

- `EdgePasteboard-0.2.2-macOS.dmg`
- `EdgePasteboard-0.2.2-macOS.dmg.sha256`

將兩個檔案放在同一資料夾後，可以在「終端機」驗證安裝檔是否完整：

```bash
shasum -a 256 -c EdgePasteboard-0.2.2-macOS.dmg.sha256
```

`EdgePasteboard-0.2.2-macOS.zip` 供應用程式內更新使用，普通安裝無須手動下載或解壓。

## 安裝與升級

首次安裝時開啟 DMG，將應用程式拖入「應用程式」資料夾。如果已安裝 v0.2.1，
可以從選單列選擇「檢查更新…」。確認後，Sparkle 會完成下載、替換及重新啟動，
剪貼簿記錄和設定會保持不變。

現時提供的是未經 Apple Developer ID 簽署及公證的公開測試版本。第一次開啟時請
在應用程式上按右鍵並選擇「開啟」；如果仍然被阻擋，請到「系統設定 > 私隱與保安」
選擇仍要開啟。

測試版本使用 ad-hoc 簽署，更新後 macOS 仍可能要求重新授予剪貼簿或輔助使用權限。
如果無法使用自動貼上，請在「系統設定 > 私隱與保安 > 輔助使用」刪除舊記錄，
再重新加入 `/Applications/EdgePasteboard.app` 並開啟權限。

## 系統要求

- macOS 14 或以上版本
- macOS 26 使用系統原生 Liquid Glass；較早系統使用對應版本的原生選單樣式

問題和建議可以直接提交到
[Gitee Issues](https://gitee.com/beyondego/EdgePasteboard/issues)。
