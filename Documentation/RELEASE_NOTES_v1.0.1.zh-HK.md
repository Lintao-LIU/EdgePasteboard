# Edge Pasteboard v1.0.1

[简体中文](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.1.md) | [English](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.1.en.md) | [繁體中文（香港）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.1.zh-HK.md) | [繁體中文（台灣）](https://gitee.com/beyondego/EdgePasteboard/blob/main/Documentation/RELEASE_NOTES_v1.0.1.zh-TW.md)

這個修補版本修正剪貼簿卡片的滑鼠互動及長文字預覽問題。

## 修正

- 修正滑鼠移到文字預覽後，輸入游標仍然殘留的問題。
- 修正文字預覽攔截滑鼠事件，令其他卡片無法選取的問題。
- 修正點按長文字後進入互動狀態，遮擋卡片底部複製時間的問題。
- 長文字仍最多顯示四行，完整內容透過提示查看，卡片高度保持穩定。

## 下載

首次安裝或手動升級請下載：

- `EdgePasteboard-1.0.1-macOS.dmg`
- `EdgePasteboard-1.0.1-macOS.dmg.sha256`

驗證安裝檔：

```bash
shasum -a 256 -c EdgePasteboard-1.0.1-macOS.dmg.sha256
```

`EdgePasteboard-1.0.1-macOS.zip` 及對應的 `.sha256` 供應用程式內更新使用，普通安裝無須手動下載或解壓。

## 安裝與升級

首次安裝時開啟 DMG，將應用程式拖入「應用程式」。如果已安裝 v1.0.0，可以從選單列選擇「檢查更新…」，確認後由 Sparkle 完成下載、替換及重新啟動，歷史記錄及設定會保留。

目前安裝檔仍使用 ad-hoc 簽署，尚未使用 Apple Developer ID 簽署及公證。第一次啟動時如果被 macOS 阻擋，請在應用程式上按右鍵並選擇「開啟」；如果仍然無法開啟，請到「系統設定 > 私隱與保安」選擇仍要開啟。升級後 macOS 可能要求重新授予剪貼簿或輔助使用權限。

## 系統要求

- macOS 14 或以上版本
- macOS 26 使用系統原生 Liquid Glass；較早版本使用相應的原生選單外觀
