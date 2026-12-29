<div align="center">

<img src="Touch-Tab/Assets.xcassets/AppIcon.appiconset/AppIcon_256x256.png" width="88" height="88" alt="Touch-Tab Icon">

# Touch-Tab

**Switch non-full-screen apps on macOS with a 3-finger trackpad swipe.**  
在 macOS 上通过触控板三指轻扫快速切换非全屏应用。

[![Release](https://img.shields.io/github/v/release/Shell-human/Touch-Tab?style=flat-square&label=Release)](https://github.com/Shell-human/Touch-Tab/releases)
[![macOS](https://img.shields.io/badge/macOS-14.0%20--%2027-000000?style=flat-square&logo=apple&logoColor=white)](#english-guide)
[![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-arm64-333333?style=flat-square)](#english-guide)
[![Swift 6](https://img.shields.io/badge/Swift-6-F05138?style=flat-square&logo=swift&logoColor=white)](#english-guide)

[中文说明](#中文说明) · [English Guide](#english-guide) · [Releases](https://github.com/Shell-human/Touch-Tab/releases)

<sub>Forked from <a href="https://github.com/ris58h/Touch-Tab">ris58h/Touch-Tab</a> — modernized in Swift 6 with tunable gestures, Apple Silicon native optimization, and a minimal background footprint.</sub>

<br>

<img src="Preferences.png" width="320" alt="Touch-Tab Preferences">

</div>

---

## 中文说明

### 特性

- **三指轻扫切换**：三指左右轻扫直接切换应用；轻扫后手指保持触碰即可呼出系统 App Switcher，继续滑动自由选择。
- **手感可精细调校**：在偏好设置中自定义轻扫灵敏度、切换延迟与帧率无关的动态手势加速度（同时适配 60Hz 与 120Hz ProMotion 屏幕）。
- **防后台误滚**：三指水平轻扫期间拦截底层触控板滚动事件，避免后台窗口内容意外滚动。
- **极致轻量常驻**：纯 AppKit 后台入口（设置窗口按需加载 SwiftUI）、零后台轮询、无堆分配 3 指手势热路径；原生 `arm64` 可执行文件仅 ~160 KB，静默常驻内存约 10 MB。
- **无感后台体验**：支持开机自启（登录自动启动时静默运行不弹窗）、隐藏菜单栏图标，内置中/英双语界面。

### 系统要求与前置设置

> [!IMPORTANT]
> - **系统与芯片**：Apple Silicon（M 系列芯片），支持 **macOS 14.0 (Sonoma) 及以上**（基于 macOS 27 Golden Gate SDK 原生构建）。Intel Mac 用户请使用 [v2.0](https://github.com/Shell-human/Touch-Tab/releases/tag/v2.0) 通用版本。
> - **关闭系统三指手势冲突**：前往 `系统设置 > 触控板 > 更多手势 > 在全屏幕应用之间轻扫`，将其**关闭**或改为「**用四指轻扫**」，否则系统默认手势会截获三指事件。
> - **关闭三指拖移冲突**（如曾开启）：前往 `系统设置 > 辅助功能 > 指针控制 > 触控板选项`，关闭「**三指拖移**」或切换为其他拖移方式。

### 下载与安装

1. 前往 [Releases 页面](https://github.com/Shell-human/Touch-Tab/releases) 下载最新的 **`Touch-Tab.dmg`**（或 `Touch-Tab.zip`）。
2. 打开 `.dmg`，将 **Touch-Tab** 拖入 **Applications（应用程序）** 文件夹。
3. 首次启动后，前往 `系统设置 > 隐私与安全性 > 辅助功能`，开启 **Touch-Tab** 的权限开关。

### 使用提示

> [!TIP]
> **版本升级或重装后手势失效**：macOS 辅助功能授权与应用程序签名绑定。若更新后无法触发手势，请在 `系统设置 > 隐私与安全性 > 辅助功能` 中选中旧的 **Touch-Tab** 点击底部 **`-`** 移除，再点击 **`+`** 重新添加新版应用并勾选授权。

> [!NOTE]
> **隐藏菜单栏图标后如何重新打开设置**：从「应用程序」文件夹或通过 **Spotlight** 再次启动 Touch-Tab，即可重新呼出偏好设置窗口。

### 从源码构建

仅需安装 Xcode Command Line Tools（无需完整 Xcode）：

```bash
git clone https://github.com/Shell-human/Touch-Tab.git
cd Touch-Tab
chmod +x build_app.sh
./build_app.sh
```

脚本默认以 Swift 6 严格并发模式与 `-O -whole-module-optimization` 编译 Apple Silicon 原生二进制，并将 `Touch-Tab.app`、`Touch-Tab.dmg` 与 `Touch-Tab.zip` 输出至 `build/` 目录。如需指定最低部署版本，可通过环境变量覆盖：

```bash
DEPLOYMENT_TARGET=27.0 ./build_app.sh
```

---

## English Guide

### Features

- **3-Finger App Switching**: Swipe left or right with three fingers to switch apps; hold your fingers on the trackpad after swiping to keep the native macOS App Switcher open and scrub between apps.
- **Tunable Gesture Feel**: Customize swipe sensitivity, switching delay, and frame-rate-independent gesture acceleration (consistent across both 60Hz and 120Hz ProMotion displays).
- **Background Scroll Suppression**: Swallows horizontal 3-finger gesture events while switching so underlying windows never scroll accidentally.
- **Ultra-Lightweight Background Footprint**: Pure AppKit entry point (SwiftUI loads lazily only when Preferences opens), zero background polling timers, and a zero-allocation 3-finger gesture hot path — ~160 KB native `arm64` binary and ~10 MB idle memory footprint.
- **Stay-Out-of-the-Way UX**: Supports silent Launch at Login (no Preferences popup on auto-start), optional menu bar icon hiding, and native English / Simplified Chinese localization.

### Requirements & Prerequisites

> [!IMPORTANT]
> - **Platform**: Apple Silicon Macs running **macOS 14.0 (Sonoma) or later** (built natively against the macOS 27 Golden Gate SDK). For Intel Macs, download the final Universal release at [v2.0](https://github.com/Shell-human/Touch-Tab/releases/tag/v2.0).
> - **Disable System 3-Finger Swipe Conflict**: Open `System Settings > Trackpad > More Gestures > Swipe between full-screen apps` and set it to **Off** or **Swipe with four fingers**, otherwise macOS intercepts 3-finger swipes first.
> - **Disable Three-Finger Drag Conflict** (if enabled): Open `System Settings > Accessibility > Pointer Control > Trackpad Options` and disable **Three-Finger Drag** (or switch dragging style).

### Installation

1. Download the latest **`Touch-Tab.dmg`** (or `Touch-Tab.zip`) from the [Releases page](https://github.com/Shell-human/Touch-Tab/releases).
2. Open the disk image and drag **Touch-Tab** into your **Applications** folder.
3. Launch the app and grant Accessibility access under `System Settings > Privacy & Security > Accessibility`.

### Tips

> [!TIP]
> **Gestures stop working after upgrading**: macOS ties Accessibility permissions to an app's code signature. Remove the old **Touch-Tab** entry using **`-`** under `System Settings > Privacy & Security > Accessibility`, then re-add the updated app with **`+`**.

> [!NOTE]
> **Reopening Preferences when the menu bar icon is hidden**: Simply launch **Touch-Tab** again from your Applications folder or via **Spotlight** to bring back the Preferences window.

### Building from Source

Requires only Apple Command Line Tools (no full Xcode installation needed):

```bash
git clone https://github.com/Shell-human/Touch-Tab.git
cd Touch-Tab
chmod +x build_app.sh
./build_app.sh
```

The build script compiles an optimized Swift 6 Apple Silicon binary (`-O -whole-module-optimization`) and outputs `Touch-Tab.app`, `Touch-Tab.dmg`, and `Touch-Tab.zip` under `build/`. To override the minimum macOS deployment target:

```bash
DEPLOYMENT_TARGET=27.0 ./build_app.sh
```

---

### Credits

Originally created by [Ilya Rodionov (`ris58h/Touch-Tab`)](https://github.com/ris58h/Touch-Tab). Maintained and modernized by [Shell-human](https://github.com/Shell-human).
