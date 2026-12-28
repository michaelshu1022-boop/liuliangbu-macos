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

### 里程碑 2：按应用流量与本地历史
Milestone 2 增加了两部分能力：

**按应用流量**
- 概览页列出本机各进程/应用的上传、下载实时速率，以及本次运行期间的累计流量。
- 数据来自 macOS 自带的 `nettop` 工具：应用在本机启动它，两次采样相隔 1 秒，相减得到每个进程的字节/秒。这是一条**真实采集路径**，不依赖任何账号或联网服务。
- 如果 `nettop` 不存在、被沙箱拦截或返回空数据，界面会**明确显示「按应用流量不可用」**，并且不显示任何数字——不会用编造的数值冒充真实流量。
- 菜单栏下拉里也会显示此刻最忙的应用，或同样如实显示不可用状态。

**本地历史**
- 每秒的采样写入本机 SwiftData 数据库（`HourlyUsage` 整机每小时一行，`AppHourlyUsage` 每个应用每小时一行），因此数据库按小时增长，而不是按秒增长。
- 概览页可以按 **今日 / 本周 / 本月** 查看用量，并有一张简单的按小时分布柱状图。
- 概览页的 **Top Apps** 现在来自这份按应用数据（所选周期内累计最多者排前），并保留周期合计。

**仍在范围之外**（后续里程碑再做）：流量上限与告警、断开/限速、导出、菜单栏模式切换、热力图、Wi‑Fi 过滤。

### 里程碑 3：域名视图与代理归因

主窗口顶部有「概览 / 域名」两个标签页，菜单栏下拉菜单里也有「打开域名视图…」入口。原有的按应用流量、今日/本周/本月历史、菜单栏整机 ↑↓ 实时速率都保持不变。

- **域名视图**：按远端主机归集的流量。走的是本机真实采集路径——调用系统自带的 `/usr/bin/nettop`（`-m tcp,udp` 按连接取行，`-J bytes_in,bytes_out` 读字节计数），两次采样相隔 1 秒相减得到每秒速率，再用 `getnameinfo` 在本机反查名称（不会向域名服务器发查询），查不到就保留 IP 地址，绝不猜域名。若 `nettop` 不存在、被沙盒拒绝或返回空数据，界面明确显示「按域名流量不可用」，**不显示任何数字**。按小时汇总的域名历史存在本机 SwiftData 里。
- **应用与网站对应**：**明确标注不可用**。可读到的计数器并不能说明哪个应用打开了哪条连接，所以界面如实说明无法给出对应关系，不做任何猜测。
- **代理/VPN 归因**：基于本机真实可读的信号——`/sbin/route -n get default` 看默认路由是否走在 `utun`/`ppp`/`ipsec` 等隧道接口上，以及 `CFNetworkCopySystemProxySettings` 看系统是否配置了代理。界面会显示「流量正在经过隧道 / 已配置系统代理 / 同时经过 / 未检测到」，读不到信号时明确显示「VPN / 代理归因不可用」。按连接的逐字节归因需要网络扩展权限，本节点**不做**，也不声称做过；在每个小时的历史里记录当小时的归因状态。
- **范围之外**：流量上限与告警、断开/限速/配额、导出、菜单栏模式切换，留到后续里程碑。

**说明**：本机没有 Xcode 工具链，Swift 代码**未经过 Xcode 编译**，只通过了 `Checks/verify.py` 的离线静态检查。工程文件由外部工具从 `project.yml` 生成（macOS 14.0，Bundle ID `com.example.liuliangbu`）。

> 说明：本仓库中的 Swift 代码**没有在这个环境里用 Xcode 编译过**（此处没有 Xcode 工具链）。`Checks/verify.py` 只做离线静态检查。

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

### 里程碑 2：依應用程式的流量與本機歷史
Milestone 2 新增了兩部分功能：

**依應用程式的流量**
- 概覽頁列出本機各行程/應用程式的上傳、下載即時速率，以及這次執行期間的累計流量。
- 資料來自 macOS 內建的 `nettop` 工具：應用程式在本機啟動它，兩次取樣相隔 1 秒，相減得到每個行程的位元組/秒。這是一條**真實採集路徑**，不依賴任何帳號或連網服務。
- 如果 `nettop` 不存在、被沙箱攔截或回傳空資料，介面會**明確顯示「依應用程式的流量無法取得」**，並且不顯示任何數字——不會用編造的數值冒充真實流量。
- 選單列下拉也會顯示此刻最忙的應用程式，或同樣如實顯示無法取得的狀態。

**本機歷史**
- 每秒的取樣寫入本機 SwiftData 資料庫（`HourlyUsage` 整機每小時一列，`AppHourlyUsage` 每個應用程式每小時一列），因此資料庫按小時成長，而不是按秒成長。
- 概覽頁可以按 **今日 / 本週 / 本月** 查看用量，並有一張簡單的按小時分布長條圖。
- 概覽頁的 **Top Apps** 現在來自這份依應用程式的資料（所選週期內累計最多者排前），並保留週期合計。

**仍在範圍之外**（後續里程碑再做）：流量上限與告警、斷開/限速、匯出、選單列模式切換、熱力圖、Wi‑Fi 過濾。

### 里程碑 3：網域檢視與代理歸因

主視窗頂端有「概覽 / 網域」兩個分頁，選單列下拉選單裡也有「開啟網域檢視…」入口。原有的依應用程式流量、今日/本週/本月歷史、選單列整機 ↑↓ 即時速率都維持不變。

- **網域檢視**：依遠端主機彙整的流量。走的是本機真實採集路徑——呼叫系統內建的 `/usr/bin/nettop`（`-m tcp,udp` 依連線取列，`-J bytes_in,bytes_out` 讀位元組計數），兩次取樣相隔 1 秒相減得到每秒速率，再用 `getnameinfo` 在本機反查名稱（不會向網域名稱伺服器發出查詢），查不到就保留 IP 位址，絕不猜測網域。若 `nettop` 不存在、被沙盒拒絕或回傳空資料，介面明確顯示「依網域的流量無法取得」，**不顯示任何數字**。依小時彙整的網域歷史存在本機 SwiftData 裡。
- **應用程式與網站對應**：**明確標示無法取得**。可讀到的計數器並不能說明哪個應用程式開啟了哪條連線，所以介面如實說明無法給出對應關係，不做任何猜測。
- **代理/VPN 歸因**：基於本機真實可讀的訊號——`/sbin/route -n get default` 看預設路由是否走在 `utun`/`ppp`/`ipsec` 等通道介面上，以及 `CFNetworkCopySystemProxySettings` 看系統是否設定了代理。介面會顯示「流量正在經過通道 / 已設定系統代理 / 同時經過 / 未偵測到」，讀不到訊號時明確顯示「VPN / 代理歸因無法取得」。依連線的逐位元組歸因需要網路擴充權限，本節點**不做**，也不聲稱做過；每個小時的歷史裡記錄當小時的歸因狀態。
- **範圍之外**：流量上限與告警、斷開/限速/配額、匯出、選單列模式切換，留到後續里程碑。

**說明**：本機沒有 Xcode 工具鏈，Swift 程式碼**未經過 Xcode 編譯**，只通過了 `Checks/verify.py` 的離線靜態檢查。專案檔由外部工具從 `project.yml` 產生（macOS 14.0，Bundle ID `com.example.liuliangbu`）。

> 說明：本倉庫中的 Swift 程式碼**沒有在這個環境裡用 Xcode 編譯過**（此處沒有 Xcode 工具鏈）。`Checks/verify.py` 只做離線靜態檢查。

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

### Milestone 2: per-app traffic and local history
Milestone 2 adds two things:

**Per-app traffic**
- The Overview screen lists this Mac's processes/apps with their live upload and download rates and their cumulative traffic for the current run.
- The numbers come from `nettop`, the tool that ships with macOS: the app launches it locally, takes two samples one second apart and subtracts them to get bytes per second for each process. That is a **real collection path** — no account and no online service involved.
- If `nettop` is missing, blocked by the sandbox or returns nothing, the screen says plainly that **per-app traffic is unavailable** and shows no numbers at all — invented values are never presented as real traffic.
- The menu bar dropdown shows the busiest app right now, or the same honest unavailable state.

**Local history**
- Every one-second sample goes into the app's own SwiftData database (`HourlyUsage`: one row per hour for the whole Mac; `AppHourlyUsage`: one row per hour per app), so the database grows by the hour rather than by the second.
- The Overview screen can be viewed by **Today / This Week / This Month**, with a simple hourly bar chart.
- **Top Apps** now comes from this per-app data (largest total in the chosen period first), and the period totals are still there.

**Still out of scope** (later milestones): quotas and alerts, disconnect/throttling, export, menu-bar mode switching, heatmap, Wi‑Fi filtering.

### Milestone 3: domain view and proxy attribution

The main window has two tabs at the top, Overview and Domains, and the menu bar menu has an "Open Domains…" entry. The per-app traffic, the today/week/month history and the whole-Mac ↑ ↓ live rate in the menu bar are unchanged.

- **Domain view**: traffic grouped by remote host. It uses a real local collection path — the system's own `/usr/bin/nettop` (`-m tcp,udp` for per-connection rows, `-J bytes_in,bytes_out` for the byte counters), two samples one second apart subtracted to get bytes per second, then `getnameinfo` for a local name lookup (no query is sent to a name server). When no name can be resolved the address is kept — a domain is never guessed. If `nettop` is missing, denied by the sandbox or returns nothing, the screen says "Per-domain traffic is unavailable" and shows **no numbers at all**. Hourly domain history is kept in the app's own local SwiftData store.
- **App ↔ website mapping**: **explicitly marked unavailable.** The readable counters do not say which app opened which connection, so the screen says so honestly and guesses nothing.
- **Proxy / VPN attribution**: based on signals the Mac really does expose — `/sbin/route -n get default` to see whether the default route goes through a tunnel interface such as `utun`/`ppp`/`ipsec`, and `CFNetworkCopySystemProxySettings` to see whether a system proxy is configured. The screen shows "going through a tunnel / a system proxy is configured / both / none detected", and "VPN / proxy attribution is unavailable" when the signals cannot be read. Per-connection byte attribution would need a network extension entitlement, so this milestone does **not** do it and does not claim to; each hour of history records which state was in effect.
- **Out of scope**: quotas and alerts, disconnect/throttling, export, menu-bar mode switching — left to later milestones.

**Note**: this machine has no Xcode toolchain, so the Swift code has **not been compiled with Xcode** — only the offline static checks in `Checks/verify.py` were run. The project file is generated from `project.yml` by an external tool (macOS 14.0, bundle ID `com.example.liuliangbu`).

> Note: the Swift in this repository has **not been compiled with Xcode in this environment** (there is no Xcode toolchain here). `Checks/verify.py` only runs offline static checks.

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
