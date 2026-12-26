<div align="center">
  <h1>KeepAlive</h1>
  <p><b>跑長時間指令時讓 Mac 保持清醒，螢幕照常關閉</b></p>
  <p><a href="README.md">English</a> · 繁體</p>
</div>

## 功能

- **一鍵開關**：在選單列直接開啟或關閉防睡眠
- **定時開啟**：30 分鐘到 8 小時，附倒數，時間到自動關閉
- **跟隨指令**：選一個終端機裡正在跑的指令，結束後自動恢復正常睡眠
- **一鍵更新**：有新版時在選單提示，點了才會安裝
- **結束通知**：指令跑完或時間到時通知你
- **低電量保護**：沒接電源且電量降到 20% 時恢復正常睡眠，避免忘記關而耗盡電池
- **螢幕控制**：預設讓螢幕照常關閉，需要時也能保持開啟

## 快速開始

KeepAlive 支援 macOS 13 及更高版本，相容 Intel 與 Apple Silicon 晶片。

```bash
curl -fsSL https://raw.githubusercontent.com/sz9751210/KeepAlive/main/install.sh | bash
```

指令碼會下載最新版、驗證檔案、安裝到 `/Applications` 並開啟，之後重跑一次就能更新。

開啟後看選單列的咖啡杯，空心是正常睡眠，實心是防睡眠中。

想要登入時自動啟動，在選單勾選**登入時自動啟動**。

## 使用須知

- KeepAlive 啟動時和每天會各向 GitHub 檢查一次更新，不會傳送其他資料
- 更新會重新啟動 KeepAlive，進行中的防睡眠會中斷，更新前會先詢問
- App 沒有經過 Apple 公證，請用上面的指令碼安裝，從瀏覽器下載的版本會被 macOS 擋下
- 通知需要你允許，第一次開啟防睡眠時 macOS 會詢問
- 通知只表示指令已結束，不代表執行成功
- 闔上筆電蓋子仍會睡眠
- 只列出前景執行的指令，包含 `tmux` 裡的，不含用 `&` 放到背景的
- 結束 KeepAlive 會立即恢復正常睡眠

## 開發

建置需要 Xcode Command Line Tools（`xcode-select --install`）。

```bash
make build                   # 建置 build/KeepAlive.app
make run                     # 建置並開啟
make install                 # 建置並複製到 /Applications
make test                    # 用 pmset 檢查每種模式，約 15 秒
make test-install            # 用本機發布檔檢查 install.sh
make clean                   # 移除建置產物
```

發布新版時，先更新 `Resources/Info.plist` 的版本號並提交，再推送對應的 Tag，例如 `v1.0.1`，GitHub Actions 會自動測試、建置並發布。

```text
Sources/      App 程式碼
Resources/    Info.plist
Tests/        App 與安裝指令碼測試，不需要 Xcode
install.sh    安裝指令碼，也內建在 App 裡供更新使用
```

## 授權

KeepAlive 以 MIT 授權開源，詳見 [LICENSE](LICENSE)。
