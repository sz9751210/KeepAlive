<div align="center">
  <h1>KeepAlive</h1>
  <p><b>跑長時間指令時讓 Mac 保持清醒，螢幕照常關閉</b></p>
  <p><a href="README.md">English</a> · 繁體</p>
</div>

## 功能

- **一鍵開關**：在選單列直接開啟或關閉防睡眠
- **定時開啟**：30 分鐘到 8 小時，附倒數，時間到自動關閉
- **跟隨指令**：選一個終端機裡正在跑的指令，結束後自動恢復正常睡眠
- **螢幕控制**：預設讓螢幕照常關閉，需要時也能保持開啟

## 快速開始

KeepAlive 支援 macOS 13 及更高版本，建置需要 Xcode Command Line Tools（`xcode-select --install`）。

```bash
git clone https://github.com/sz9751210/KeepAlive.git
cd KeepAlive
make install                 # 建置並複製到 /Applications
open /Applications/KeepAlive.app
```

開啟後看選單列的咖啡杯，空心是正常睡眠，實心是防睡眠中。

想要登入時自動啟動，到**系統設定 > 一般 > 登入項目**加入 KeepAlive。

## 使用須知

- 闔上筆電蓋子仍會睡眠
- 只列出前景執行的指令，包含 `tmux` 裡的，不含用 `&` 放到背景的
- 結束 KeepAlive 會立即恢復正常睡眠

## 開發

```bash
make build                   # 建置 build/KeepAlive.app
make run                     # 建置並開啟
make test                    # 用 pmset 檢查每種模式，約 15 秒
make clean                   # 移除建置產物
```

```text
Sources/      App 程式碼
Resources/    Info.plist
Tests/        測試程式，不需要 Xcode
```

## 授權

KeepAlive 以 MIT 授權開源，詳見 [LICENSE](LICENSE)。
