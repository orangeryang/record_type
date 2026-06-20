# 喵记 MeowType

一个马卡龙 / 果冻风、猫咪吉祥物的 **原生 macOS** 键盘记录分析应用。常驻状态栏，
在本机统计你的键盘节奏，并用一组可爱的可视化把数据呈现出来。

> 设计来源：Claude Design 手稿 `喵记 MeowType.dc.html`，本仓库用 SwiftUI + AppKit 原生实现。

## 功能

- **状态栏小猫图标**：六种可切换动画 —— 🔥 发热变色、🐰 弹跳、〰️ 波形、🏃 奔跑、⌨️ 打字、🌀 甩尾，速度随「动画强度」变化。
- **下拉小窗**：今日总数、实时 WPM、本次会话、活跃时长，一键暂停 / 打开主面板 / 退出。
- **主窗口**（侧边导航，6 屏）：
  - **总览** —— 今日按键总数 + 走势、实时速度、活跃时长、手滑率、最爱按键。
  - **键盘热力图** —— 虚拟键盘按真实频次「冷 → 热」上色，含左右手占比、最辛苦手指。
  - **高频时段曲线** —— 今日 / 昨日对比曲线 + 高峰标记。
  - **频次排行** —— Top 8 按键条形榜 + 按键分类环图。
  - **趋势回顾** —— 本周柱状 + 近 5 周日历热度 + 连续记录。
  - **设置** —— 记录开关、仅统计隐私边界、密码框排除、开机自启、动画风格与强度。

## 隐私

始终启用 **「仅统计模式」**：只累加每个键的频次与时间分布，**敲完即丢弃实际字符顺序，
不保存按键序列，永不还原成可读文本，所有数据只存在本机**（`~/Library/Application Support/MeowType/stats.json`）。
检测到系统安全输入（密码框）时自动跳过记录。正常启动日志不输出本机可执行路径；如需排查权限，
可显式运行 `MeowType --checkperm` 查看当前二进制路径与授权状态。

## 构建与运行

需要 Swift 工具链（命令行工具即可，无需完整 Xcode）。

```bash
# 编译并打包成 .app（含 ad-hoc 签名）
./scripts/build_app.sh release

# 打开
open "build/喵记 MeowType.app"
```

开发期也可直接：

```bash
swift build && swift run
```

### 测试

聚合逻辑的单元测试在 `Tests/MeowTypeTests`（净 WPM、连续天数、左右手占比、分类占比、
周 / 日历分解等纯函数）。XCTest 随完整 Xcode 提供，命令行工具不含，所以默认的
`xcode-select` 指向 CommandLineTools 时需临时切到 Xcode 工具链运行：

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test
```

> 想让 `swift test` 直接可用，可永久切换：`sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`。

只装了命令行工具时，用内置自检覆盖同一套断言（额外会离屏渲染各视图为 PNG）：

```bash
swift run MeowType --selftest /tmp/meow_selftest
```

### 授予权限

首次运行后，需在 **系统设置 → 隐私与安全性 → 输入监控** 中勾选「喵记 MeowType」，
应用才能统计键盘事件。设置页里有「去授权」按钮可直接跳转。未授权或尚无真实数据时界面显示空状态，
授权并开始敲击后即切换为真实统计。

## 工程结构

```
Sources/MeowType/
  MeowTypeApp.swift          # @main + AppDelegate：用 AppKit 托管主窗口（NSWindow）
  Theme.swift                # 马卡龙配色、圆体字、heat() 取色、卡片样式
  Models/
    KeyMap.swift             # 虚拟键码 → 标签/分类/手指，键盘布局
    AppSettings.swift        # 用户设置（UserDefaults）
    StatsStore.swift         # 事件聚合中枢 + 持久化 + 派生快照
  Monitor/
    KeyboardMonitor.swift    # CGEventTap 只读监听 + 权限处理 + 密码框排除
    StatusBarController.swift # NSStatusItem 动画节奏 + NSPopover 下拉小窗
    CatIconRenderer.swift    # 无状态绘制器：按风格/相位/强度逐帧渲染状态栏小猫
  Views/                     # 6 个分区视图、侧边栏、菜单栏小窗、猫脸吉祥物、图表
scripts/build_app.sh         # 打包脚本
scripts/gen_icon.sh          # 生成应用图标 AppIcon.icns
Resources/Info.plist         # 应用配置
Resources/AppIcon.icns       # 应用图标
Tests/MeowTypeTests/         # 聚合逻辑单元测试（XCTest）
```

## 实现要点

- **解耦记录与渲染**：监听回调里只做 O(1) 计数；UI 由 0.6s 计时器从原子计数器重建快照，
  高频敲击不会触发逐次重绘。
- **平滑曲线**：移植设计稿的 Catmull-Rom 插值，渐变面积折线与原型一致。
- **字体**：用系统圆体（SF Rounded）替代设计稿的 Baloo 2 / Nunito，保持可爱观感且无需打包字体。
- **AppKit 外壳**：主窗口与状态栏由 AppKit（`NSWindow` / `NSStatusItem`）托管、SwiftUI 只渲染内容。
  状态栏小猫用 `Timer` + CoreGraphics 逐帧重绘，这样才能实现 SwiftUI `MenuBarExtra` 的静态 label
  无法做到的连续动画。
