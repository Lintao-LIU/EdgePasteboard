# Edge Pasteboard v0.2.1

[简体中文](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.1.md) | [English](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.1.en.md) | [繁體中文（香港）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.1.zh-HK.md) | [繁體中文（台灣）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v0.2.1.zh-TW.md)

這個版本將語言切換直接放進 App。不需要再到系統設定修改 App 語言，隨時都可以從
選單列選擇介面語言。

## 本次更新

- 選單列新增「語言」子選單。
- 提供「跟隨系統」、簡體中文、English、繁體中文（香港）和繁體中文（台灣）五種選擇。
- 切換後會自動重新啟動 App，讓選單、剪貼簿面板與提示立即使用選取的語言。
- Sparkle 更新介面會同步使用選取的語言，手動檢查與安裝更新時不會混用系統語言。
- 更新仍需從選單列手動啟動，不會在背景檢查或靜默安裝。

## 下載

首次安裝請在本 Release 的 Assets 下載：

- `EdgePasteboard-0.2.1-macOS.dmg`
- `EdgePasteboard-0.2.1-macOS.dmg.sha256`

將兩個檔案放在同一個資料夾後，可以在「終端機」驗證安裝檔是否完整：

```bash
shasum -a 256 -c EdgePasteboard-0.2.1-macOS.dmg.sha256
```

`EdgePasteboard-0.2.1-macOS.zip` 供 App 內更新使用，一般安裝不需要手動下載或解壓縮。

## 安裝與升級

首次安裝時打開 DMG，將 App 拖入「應用程式」資料夾。如果已安裝 v0.2.0，可以從
選單列選擇「檢查更新…」。確認後，Sparkle 會完成下載、取代及重新啟動，剪貼簿
歷史記錄與設定會保持不變。

目前提供的是未經 Apple Developer ID 簽署及公證的公開測試版。第一次打開時請在
App 上按右鍵並選擇「打開」；如果仍然被阻擋，請到「系統設定 > 隱私權與安全性」
選擇仍要打開。

測試版使用 ad-hoc 簽署，更新後 macOS 仍可能要求重新授予剪貼簿或輔助使用權限。
如果無法使用自動貼上，請在「系統設定 > 隱私權與安全性 > 輔助使用」刪除舊記錄，
再重新加入 `/Applications/EdgePasteboard.app` 並開啟權限。

## 系統需求

- macOS 14 或以上版本
- 原生 Liquid Glass 需要 macOS 26；較早系統會自動使用系統模糊材質

問題和建議可以直接提交到
[Gitee Issues](https://gitee.com/beyondego/EdgePasteboard/issues)。
