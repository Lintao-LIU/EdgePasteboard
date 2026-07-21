# Edge Pasteboard

[简体中文](README.md) | [English](README.en.md) | [繁體中文（香港）](README.zh-HK.md) | [繁體中文（台灣）](README.zh-TW.md)

一款原生、輕量的 macOS 剪貼簿歷史記錄工具。它安靜地待在選單列，需要時按下
`⇧⌘V`，最近複製過的內容就會從螢幕邊緣出現。

![Edge Pasteboard 底部面板](Documentation/Images/tray-bottom.png)

## 下載

[GitHub Releases](https://github.com/Lintao-LIU/EdgePasteboard/releases) | [Gitee Releases](https://gitee.com/beyondego/EdgePasteboard/releases)

支援 App 內更新的版本會在 Release Assets 提供安裝與更新檔案：

- `EdgePasteboard-<版本>-macOS.dmg`：安裝檔
- `EdgePasteboard-<版本>-macOS.dmg.sha256`：安裝檔的 SHA-256 校驗檔
- `EdgePasteboard-<版本>-macOS.zip`：供 App 內更新使用，不需要手動解壓縮
- `EdgePasteboard-<版本>-macOS.zip.sha256`：更新檔的 SHA-256 校驗檔

Edge Pasteboard 支援 macOS 14 或以上版本。v1.0.0 是第一個公開發行版本，目前安裝檔
尚未經過 Apple Developer ID 簽署及公證。第一次啟動時如果被 macOS 阻擋，請在 App 上按右鍵
並選擇「打開」；如果仍然無法開啟，請到「系統設定 > 隱私權與安全性」選擇仍要打開。

下載 DMG 與校驗檔後，可以在「終端機」確認檔案是否完整：

```bash
shasum -a 256 -c EdgePasteboard-1.0.0-macOS.dmg.sha256
```

目前的公開測試版使用 ad-hoc 簽署。由於每次建置後的程式碼身分都會改變，macOS
可能會在更新後要求重新授予剪貼簿或輔助使用權限。這是測試簽署方式的限制；所有
版本改用同一張 Developer ID 憑證簽署後，後續更新才能穩定保留這些權限。

## v1.0.0 首次發行

- 原生、輕量的 macOS 剪貼簿歷史記錄工具，支援文字、程式碼、連結、圖片與檔案歷史記錄
- 從螢幕邊緣叫出面板，支援搜尋、類型篩選、鍵盤選擇、釘選和歷史記錄保留策略
- 可選自動貼上、登入時啟動、暫停記錄，以及本機圖片儲存和自動清理
- 選單列使用原生 macOS Liquid Glass，並提供簡體中文、English、繁體中文（香港）和繁體中文（台灣）
- 透過 Gitee Release 手動檢查更新，經 EdDSA 驗證後由 Sparkle 安裝

完整版本記錄請參閱 [CHANGELOG.zh-TW.md](CHANGELOG.zh-TW.md)。

## 為什麼寫這個工具

這個專案來自一個很普通的麻煩：在瀏覽器、終端機、IDE 和聊天視窗之間切換時，
剛複製的內容常被下一次複製蓋掉。有些現有工具功能很多，但也帶來帳號、同步、
訂閱和複雜設定；有些視窗又太笨重，反而打斷正在做的事。

所以我想做一個更直接的版本：只處理這台 Mac 最近複製過的內容，快速叫出、方便用
鍵盤操作，不要求登入，也不把剪貼簿資料送到其他地方。Edge Pasteboard 還很年輕，
但它首先是我自己願意每天使用的小工具，而不是為了堆疊功能做出來的展示專案。

## 現有功能

- 記錄文字、程式碼、連結、圖片和檔案，並自動辨識內容類型
- 從螢幕底部、頂端、左側或右側叫出歷史記錄面板
- 搜尋歷史記錄，並依內容類型快速篩選
- 使用方向鍵、Return 和數字快速鍵選取及貼上
- 釘選常用內容；已釘選項目不受自動到期及數量限制影響
- 自訂保留時間和顯示數量，預設保留 30 天並顯示最近 200 筆
- 可選擇自動貼上；沒有輔助使用權限時仍可將內容還原到系統剪貼簿
- 登入時自動啟動，也可以隨時暫停記錄或一次清除所有歷史記錄
- 從選單列主動檢查 Gitee Release 更新，確認後安裝並重新啟動
- 完整介面支援簡體中文、English、繁體中文（香港）和繁體中文（台灣），並跟隨 macOS
  系統或個別 App 的語言設定；不支援的語言會預設改用簡體中文
- 在 macOS 26 使用原生 Liquid Glass，較早版本則使用系統模糊材質

![Edge Pasteboard 側邊面板](Documentation/Images/tray-side.png)

## 快速鍵

| 快速鍵 | 操作 |
| --- | --- |
| `⇧⌘V` | 顯示或隱藏剪貼簿面板 |
| `←` / `→` | 切換歷史記錄 |
| `Return` | 還原選取的內容；允許輔助使用權限後自動貼上 |
| `⌥Return` | 以純文字貼上 |
| `⌘1` ... `⌘9` | 快速選取最前面的 9 筆記錄 |
| `⌘P` | 釘選或取消釘選 |
| `Delete` | 刪除目前的記錄 |
| `Esc` | 收起面板 |

## 隱私權與資料

Edge Pasteboard 沒有帳號、雲端同步或網路上傳功能。剪貼簿歷史記錄與圖片只會儲存
在這台 Mac：

```text
~/Library/Application Support/EdgePasteboard/
```

歷史記錄檔包含版本、上一版備份與損壞隔離復原。圖片依內容雜湊值去除重複，單張
上限為 32 MiB / 8,000 萬畫素，所有圖片歷史記錄的總上限為 512 MiB。刪除、清除或
自動淘汰記錄後，相關圖片檔案也會一併移除。

macOS 的剪貼簿存取權限用來建立歷史記錄；只有在你主動開啟「自動貼上」時才需要
輔助使用權限。不想繼續記錄時，可以在選單列暫停，也可以直接清除所有歷史記錄。

## 從原始碼建置

需要 macOS、Xcode 26（或相容 Swift 6.2 的工具鏈）與 Apple Command Line Tools。

```bash
git clone https://github.com/Lintao-LIU/EdgePasteboard.git
cd EdgePasteboard
swift test
./build_app.sh
open dist/EdgePasteboard.app
```

App 使用 Swift 和 AppKit 開發，App 內更新使用鎖定版本的 Sparkle 2。發行前的建置、
測試與安裝檔檢查請參閱 [VERIFICATION.md](Documentation/VERIFICATION.md)，模組劃分
請參閱 [ARCHITECTURE.md](Documentation/ARCHITECTURE.md)。

## 製作 Release

維護者可以執行：

```bash
MARKETING_VERSION=1.0.0 \
CURRENT_PROJECT_VERSION=9 \
UPDATE_APPCAST=1 \
Scripts/build_dmg.sh
```

指令碼會執行 Release 建置、巢狀程式碼簽署、建立 DMG、掛載自我檢查與校驗，並在
`dist/` 產生可上傳到 GitHub 或 Gitee Release Assets 的 DMG、OTA ZIP 及各自的 `.sha256`
檔案。`UPDATE_APPCAST=1` 也會使用鑰匙圈中的 EdDSA 私密金鑰更新儲存庫根目錄的
`appcast.xml`。完整發行順序與金鑰備份要求請參閱
[UPDATES.md](Documentation/UPDATES.md)。

設定 Developer ID 與公證憑證後，可以建立適合正式公開發行的安裝檔：

```bash
NOTARYTOOL_PROFILE=EdgePasteboard-Notary Scripts/build_dmg.sh
```

程式碼簽署、公證及未來拆分 App Store target 的界線請參閱 [SIGNING.md](SIGNING.md)。

## 意見與參與

這個專案會先把基礎體驗做好，再考慮擴充功能。遇到問題、有改進建議，或想一起
完善它，都可以直接到 [GitHub Issues](https://github.com/Lintao-LIU/EdgePasteboard/issues)
或 [Gitee Issues](https://gitee.com/beyondego/EdgePasteboard/issues) 提出；重現步驟、
macOS 版本和螢幕截圖通常最有幫助。我們也歡迎 Pull Request，
提交前請先閱讀 [CONTRIBUTING.md](CONTRIBUTING.md) 並執行一次 `swift test`。安全性
問題請依照 [SECURITY.md](SECURITY.md) 的方式私下回報。

## 開源授權

Edge Pasteboard 採用 [MIT License](LICENSE)。你可以使用、修改和散布程式碼，也能
用於商業專案，但必須保留原始版權及授權聲明。
