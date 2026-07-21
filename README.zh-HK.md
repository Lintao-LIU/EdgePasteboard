# Edge Pasteboard

[简体中文](README.md) | [English](README.en.md) | [繁體中文（香港）](README.zh-HK.md) | [繁體中文（台灣）](README.zh-TW.md)

一款原生、輕巧的 macOS 剪貼簿記錄工具。它安靜地留在選單列，需要時按下
`⇧⌘V`，最近複製過的內容就會從螢幕邊緣出現。

![Edge Pasteboard 底部托盤](Documentation/Images/tray-bottom.png)

## 下載

[GitHub Releases](https://github.com/Lintao-LIU/EdgePasteboard/releases) | [Gitee Releases](https://gitee.com/beyondego/EdgePasteboard/releases)

支援應用程式內更新的版本會在 Release Assets 提供安裝及更新檔案：

- `EdgePasteboard-<版本>-macOS.dmg`：安裝檔案
- `EdgePasteboard-<版本>-macOS.dmg.sha256`：安裝檔案的 SHA-256 校驗檔
- `EdgePasteboard-<版本>-macOS.zip`：供應用程式內更新使用，無須手動解壓
- `EdgePasteboard-<版本>-macOS.zip.sha256`：更新檔案的 SHA-256 校驗檔

Edge Pasteboard 支援 macOS 14 或以上版本。v1.0.0 是首個公開發行版本，目前安裝檔
尚未以 Apple Developer ID 簽署及公證。第一次啟動時如果被 macOS 阻擋，請在應用程式上按
右鍵並選擇「開啟」；如果仍然無法開啟，請到「系統設定 > 私隱與保安」選擇仍要開啟。

下載 DMG 及校驗檔後，可以在「終端機」確認檔案是否完整：

```bash
shasum -a 256 -c EdgePasteboard-1.0.0-macOS.dmg.sha256
```

現時的公開測試版本使用 ad-hoc 簽署。由於每次建構後的程式碼身分都會改變，macOS
可能會在更新後要求重新授予剪貼簿或輔助使用權限。這是測試簽署方式的限制；所有
版本改用同一張 Developer ID 憑證簽署後，更新才可以穩定保留這些權限。

## v1.0.0 首次發行

- 原生、輕巧的 macOS 剪貼簿記錄工具，支援文字、程式碼、連結、圖片及檔案記錄
- 從螢幕邊緣叫出托盤，支援搜尋、類型篩選、鍵盤選擇、釘選及記錄保留策略
- 可選自動貼上、登入時啟動、暫停記錄，以及本機圖片儲存和自動清理
- 選單列使用原生 macOS Liquid Glass，並提供簡體中文、English、繁體中文（香港）和繁體中文（台灣）
- 透過 Gitee Release 手動檢查更新，經 EdDSA 驗證後由 Sparkle 安裝

完整版本記錄請參閱 [CHANGELOG.zh-HK.md](CHANGELOG.zh-HK.md)。

## 為甚麼寫這個工具

這個專案源自一個很普通的麻煩：在瀏覽器、終端機、IDE 和聊天視窗之間切換時，
剛複製的內容經常被下一次複製蓋過。有些現成工具功能很多，但同時帶來帳戶、同步、
訂閱和複雜設定；有些視窗又太笨重，反而打斷正在做的事。

所以我想做一個更直接的版本：只處理這部 Mac 最近複製過的內容，快速叫出、方便用
鍵盤操作，不要求登入，也不把剪貼簿資料送到其他地方。Edge Pasteboard 還很年輕，
但它首先是我自己願意每天使用的小工具，而不是為了堆疊功能而做的展示專案。

## 現有功能

- 記錄文字、程式碼、連結、圖片和檔案，並自動辨識內容類型
- 從螢幕底部、頂部、左側或右側叫出記錄托盤
- 搜尋記錄，並按內容類型快速篩選
- 使用方向鍵、Return 和數字快速鍵選取及貼上
- 釘選常用內容；已釘選項目不受自動到期及數量限制影響
- 自訂保留時間和顯示數量，預設保留 30 日並顯示最近 200 項
- 可選擇自動貼上；沒有輔助使用權限時仍可將內容還原到系統剪貼簿
- 登入時自動啟動，亦可隨時暫停記錄或一次清除所有記錄
- 從選單列主動檢查 Gitee Release 更新，確認後安裝並重新啟動
- 完整介面支援簡體中文、English、繁體中文（香港）和繁體中文（台灣），並跟隨 macOS
  系統或個別應用程式的語言設定；不支援的語言會預設改用簡體中文
- 在 macOS 26 使用原生 Liquid Glass，較早版本則使用系統模糊材質

![Edge Pasteboard 側邊托盤](Documentation/Images/tray-side.png)

## 快速鍵

| 快速鍵 | 操作 |
| --- | --- |
| `⇧⌘V` | 顯示或隱藏剪貼簿托盤 |
| `←` / `→` | 切換記錄 |
| `Return` | 還原所選內容；允許輔助使用權限後自動貼上 |
| `⌥Return` | 以純文字貼上 |
| `⌘1` ... `⌘9` | 快速選取最前面的 9 項記錄 |
| `⌘P` | 釘選或取消釘選 |
| `Delete` | 刪除目前記錄 |
| `Esc` | 收起托盤 |

## 私隱與資料

Edge Pasteboard 不設帳戶、雲端同步或網絡上載功能。剪貼簿記錄及圖片只會保存在
這部 Mac：

```text
~/Library/Application Support/EdgePasteboard/
```

記錄檔案包含版本、上一版本備份及損壞隔離復原。圖片按內容雜湊值去除重複，單張
上限為 32 MiB / 8,000 萬像素，所有圖片記錄合計上限為 512 MiB。刪除、清除或
自動淘汰記錄後，相關圖片檔案亦會一併移除。

macOS 的剪貼簿取用權限用來建立記錄；只有在你主動開啟「自動貼上」時才需要輔助
使用權限。不想繼續記錄時，可以在選單列暫停，亦可以直接清除所有記錄。

## 從原始碼建構

需要 macOS、Xcode 26（或相容 Swift 6.2 的工具鏈）及 Apple Command Line Tools。

```bash
git clone https://github.com/Lintao-LIU/EdgePasteboard.git
cd EdgePasteboard
swift test
./build_app.sh
open dist/EdgePasteboard.app
```

應用程式以 Swift 和 AppKit 編寫，應用程式內更新使用鎖定版本的 Sparkle 2。發佈前
的建構、測試及安裝檔檢查請參閱 [VERIFICATION.md](Documentation/VERIFICATION.md)，
模組劃分請參閱 [ARCHITECTURE.md](Documentation/ARCHITECTURE.md)。

## 製作 Release

維護者可以執行：

```bash
MARKETING_VERSION=1.0.0 \
CURRENT_PROJECT_VERSION=9 \
UPDATE_APPCAST=1 \
Scripts/build_dmg.sh
```

腳本會執行 Release 建構、巢狀程式碼簽署、建立 DMG、掛載自我檢查及校驗，並在
`dist/` 產生可上載至 GitHub 或 Gitee Release Assets 的 DMG、OTA ZIP 及各自的 `.sha256`
檔案。`UPDATE_APPCAST=1` 亦會使用鑰匙圈內的 EdDSA 私密金鑰更新儲存庫根目錄的
`appcast.xml`。完整發佈次序及金鑰備份要求請參閱
[UPDATES.md](Documentation/UPDATES.md)。

設定 Developer ID 及公證憑證後，可以建立適合正式公開發佈的安裝檔：

```bash
NOTARYTOOL_PROFILE=EdgePasteboard-Notary Scripts/build_dmg.sh
```

程式碼簽署、公證及日後分拆 App Store target 的界線請參閱 [SIGNING.md](SIGNING.md)。

## 意見與參與

這個專案會先把基本體驗做好，再考慮擴充功能。遇到問題、有改善建議，或者想一起
完善它，都可以直接到 [GitHub Issues](https://github.com/Lintao-LIU/EdgePasteboard/issues)
或 [Gitee Issues](https://gitee.com/beyondego/EdgePasteboard/issues) 提出；重現步驟、
macOS 版本和螢幕截圖通常最有幫助。我們亦歡迎 Pull Request，
提交前請先閱讀 [CONTRIBUTING.md](CONTRIBUTING.md) 並執行一次 `swift test`。安全問題
請按照 [SECURITY.md](SECURITY.md) 的方式私下報告。

## 開源授權

Edge Pasteboard 採用 [MIT License](LICENSE)。你可以使用、修改和分發程式碼，亦可
用於商業專案，但必須保留原有版權及授權聲明。
