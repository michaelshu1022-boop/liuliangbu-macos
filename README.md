# 流量簿 / Liuliangbu

原生 macOS 菜单栏网络流量监控应用（Swift / SwiftUI + `MenuBarExtra` + XcodeGen）。

**这是一个原生 macOS 应用，不是一个网站。** 没有 `index.html`，没有网页产物，没有本地 Web 服务器。
This is a **native macOS app, NOT a website**: no `index.html`, no web artifacts, no local web server.

---

## 简体中文

### 这是什么
流量簿（Liuliangbu）是一个常驻 macOS 菜单栏的本地流量监控应用。点击菜单栏里的 ↑ ↓ 速率即可看到当前速度，并从菜单打开主窗口查看概览。

### 用 Xcode 打开
项目用 [XcodeGen](https://github.com/yonaskolb/XcodeGen) 描述（`project.yml`），`.xcodeproj` 由它生成，因此不需要把 `.xcodeproj` 提交到仓库里：

```bash
# 如果还没安装 XcodeGen
brew install xcodegen

# 在项目根目录生成 Liuliangbu.xcodeproj
cd app
xcodegen generate

# 然后用 Xcode 打开
open Liuliangbu.xcodeproj
```

在 Xcode 里选择 **Liuliangbu** scheme，按 ⌘R 运行，菜单栏会出现实时速率。

### 最低系统要求
- macOS 14.0（Sonoma）或更高版本
- Xcode 15 或更高版本（Swift 5.9，开启严格并发检查 `SWIFT_STRICT_CONCURRENCY: complete`）

### 隐私原则
- **只在本地设备分析**。所有计算在你的 Mac 上完成。
- **没有账号**，无需登录或注册。
- **不上传任何流量数据**。应用内没有任何网络请求代码。
- 速率数据来自系统接口计数器（`getifaddrs`），这是一个只读、无需特权的系统调用。

### 多语言支持
- 语言可在「设置 → 语言」中切换：**跟随系统** / **简体中文** / **繁體中文** / **English**。
- 所有界面文案都通过本地化字符串读取，没有把中文硬编码成唯一 UI。
- 本地化文件：
  - `app/Liuliangbu/Resources/Localization/zh-Hans.lproj/Localizable.strings`
  - `app/Liuliangbu/Resources/Localization/zh-Hant.lproj/Localizable.strings`
  - `app/Liuliangbu/Resources/Localization/en.lproj/Localizable.strings`

### 离线自检
```bash
python3 Checks/verify.py
```
退出码 0 表示通过。

---

## 繁體中文

### 這是什麼
流量簿（Liuliangbu）是一個常駐於 macOS 選單列的本地流量監控應用程式。點一下選單列上的 ↑ ↓ 速率，即可查看目前速度，並從選單開啟主視窗查看概覽。

### 用 Xcode 開啟
專案以 [XcodeGen](https://github.com/yonaskolb/XcodeGen) 描述（`project.yml`），`.xcodeproj` 由它產生：

```bash
# 若尚未安裝 XcodeGen
brew install xcodegen

# 在專案根目錄產生 Liuliangbu.xcodeproj
cd app
xcodegen generate

# 接著用 Xcode 開啟
open Liuliangbu.xcodeproj
```

在 Xcode 中選擇 **Liuliangbu** scheme，按 ⌘R 執行，選單列就會出現即時速率。

### 最低系統需求
- macOS 14.0（Sonoma）或更新版本
- Xcode 15 或更新版本（Swift 5.9，啟用嚴格並行檢查 `SWIFT_STRICT_CONCURRENCY: complete`）

### 隱私原則
- **只在本機裝置分析**。所有運算都在你的 Mac 上完成。
- **沒有帳號**，無需登入或註冊。
- **不上傳任何流量資料**。應用程式內沒有任何網路請求程式碼。
- 速率資料來自系統介面計數器（`getifaddrs`），這是唯讀、不需特權的系統呼叫。

### 多語言支援
- 語言可在「設定 → 語言」中切換：**跟隨系統** / **简体中文** / **繁體中文** / **English**。
- 所有介面文字都透過本地化字串讀取，沒有把中文硬編碼成唯一 UI。
- 本地化檔案：
  - `app/Liuliangbu/Resources/Localization/zh-Hans.lproj/Localizable.strings`
  - `app/Liuliangbu/Resources/Localization/zh-Hant.lproj/Localizable.strings`
  - `app/Liuliangbu/Resources/Localization/en.lproj/Localizable.strings`

### 離線自我檢查
```bash
python3 Checks/verify.py
```
結束碼 0 表示通過。

---

## English

### What this is
Liuliangbu (流量簿) is a local network-traffic monitor that lives in your macOS menu bar. Click the ↑ ↓ speed in the menu bar to see the current rate and open the main window with the Overview screen.

### Open it in Xcode
The project is described with [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`project.yml`); the `.xcodeproj` is generated from it:

```bash
# If XcodeGen isn't installed yet
brew install xcodegen

# Generate Liuliangbu.xcodeproj in the project root
cd app
xcodegen generate

# Then open it in Xcode
open Liuliangbu.xcodeproj
```

Pick the **Liuliangbu** scheme, press ⌘R, and the live speed appears in the menu bar.

### Minimum requirements
- macOS 14.0 (Sonoma) or later
- Xcode 15 or later (Swift 5.9, `SWIFT_STRICT_CONCURRENCY: complete`)

### Privacy principles
- **Analysed locally on your device only.** Everything runs on your Mac.
- **No account.** No sign-in, no registration.
- **No traffic data is uploaded.** The app contains no networking code at all.
- Rates come from the system interface counters (`getifaddrs`), a read-only, unprivileged system call.

### Multilingual support
- Language can be changed in Settings → Language: **Follow System** / **Simplified Chinese** / **Traditional Chinese** / **English**.
- Every visible string comes from a localization table; Chinese is not hard-coded as the only UI.

Localization files:
- `app/Liuliangbu/Resources/Localization/en.lproj/Localizable.strings`
- `app/Liuliangbu/Resources/Localization/zh-Hans.lproj/Localizable.strings`
- `app/Liuliangbu/Resources/Localization/zh-Hant.lproj/Localizable.strings`

### Offline self-check
```bash
python3 Checks/verify.py
```
Exit code 0 means it passed.
