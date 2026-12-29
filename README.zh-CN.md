<div align="center">

<img src="Touch-Tab/Assets.xcassets/AppIcon.appiconset/AppIcon_256x256.png" width="96" height="96" alt="Touch-Tab">

<h1>Touch-Tab</h1>

<p>在 macOS 上通过触控板三指轻扫快速切换非全屏应用。</p>

<p>
  <a href="https://github.com/Shell-human/Touch-Tab/releases/latest"><strong>下载最新版</strong></a>
  &nbsp;·&nbsp;
  <a href="README.md">English</a>
  &nbsp;·&nbsp;
  <a href="LICENSE">MIT 协议</a>
</p>

<p><sub>macOS 14 – 27 &nbsp;·&nbsp; Apple Silicon &nbsp;·&nbsp; Swift 6 &nbsp;·&nbsp; ~160 KB 二进制 &nbsp;·&nbsp; ~10 MB 静默内存</sub></p>

<br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/preview-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="assets/preview-light.png">
  <img src="assets/preview-light.png" alt="Touch-Tab 偏好设置" width="760">
</picture>

</div>

---

## 简介

Touch-Tab 直接通过底层触控手势驱动 macOS 原生 `⌘Tab` 应用切换器，带来自然顺手的三指切换体验——不造冗余浮窗、不设后台轮询、不堆砌功能。

- **轻扫即切，按住选窗** — 三指左右轻扫立即切换应用；轻扫后手指保持触碰可停留并呼出系统 App Switcher 自由滑动选择。
- **精细手感调校** — 可调轻扫灵敏度、切换延迟与帧率无关的动态加速度，在 60Hz 与 120Hz ProMotion 屏幕上保持一致手感。
- **防误滚拦截** — 三指水平切换期间拦截底层手势事件，避免后台窗口内容意外滚动。
- **无感后台常驻** — 登录自启静默运行不弹窗，支持完全隐藏菜单栏图标，内置中/英双语界面。

## 安装与配置

> 需 **Apple Silicon（M 系列芯片）** 及 **macOS 14.0 (Sonoma) 或更高版本**（基于 macOS 27 Golden Gate SDK 原生构建）。Intel Mac 用户请下载最后一个通用架构版本 [v2.0](https://github.com/Shell-human/Touch-Tab/releases/tag/v2.0)。

1. 前往 [Releases](https://github.com/Shell-human/Touch-Tab/releases/latest) 下载 **`Touch-Tab.dmg`**，将 **Touch-Tab** 拖入 **Applications（应用程序）**。
2. 首次启动后，前往 `系统设置 → 隐私与安全性 → 辅助功能` 开启 **Touch-Tab** 授权。
3. 调整可能冲突的系统三指手势：

| 系统设置路径 | 建议配置 | 说明 |
| --- | --- | --- |
| `触控板 → 更多手势 → 在全屏幕应用之间轻扫` | **关闭** 或 **用四指轻扫** | 避免系统默认手势优先截获三指水平滑动 |
| `辅助功能 → 指针控制 → 触控板选项 → 使用触控板进行拖移` | 关闭 **三指拖移**（改为其他方式） | 避免三指滑动被系统识别为窗口拖拽或框选 |

<details>
<summary>版本升级后手势失效 / 隐藏菜单栏图标后重新打开设置</summary>

- **更新版本后无法触发**：macOS 辅助功能权限绑定应用签名。请在 `系统设置 → 隐私与安全性 → 辅助功能` 中选中旧的 **Touch-Tab** 点击 `−` 移除，再点击 `+` 重新添加新版并开启授权。
- **已隐藏菜单栏图标**：从「应用程序」文件夹或通过 **Spotlight** 再次运行 Touch-Tab 即可重新打开偏好设置窗口。

</details>

## 性能设计

面向全天候静默常驻打造，在活动监视器中几乎不可见：

| 维度 | 实现细节 |
| --- | --- |
| **零分配手势热路径** | 内联定容 3 指缓存（直接调用 `isEqual:` 比对触点身份）、单遍速度计算、热路径无堆分配与无 `@Observable` 开销，防抖使用硬件单调时钟 `NSEvent.timestamp`。 |
| **空闲事件快速短路** | 日常双指滚动、捏合与四指切屏等 99%+ 非三指事件直接 O(1) 放行，跳过相位遍历与状态重置；外层包裹 `autoreleasepool` 及时回收临时事件对象。 |
| **极低常驻内存** | 纯 AppKit `@main` 入口，仅在打开设置窗口时按需初始化 SwiftUI 运行时（静默常驻约 10 MB，较 SwiftUI `App` 入口降低约 33%）。 |
| **精简发布产物** | Swift 6 严格并发模式 + `-O -whole-module-optimization`、`-dead_strip` 与 `strip -x`，`arm64` 可执行文件仅约 160 KB。 |

## 从源码构建

仅需安装 Apple Command Line Tools（无需完整 Xcode）：

```bash
git clone https://github.com/Shell-human/Touch-Tab.git
cd Touch-Tab
./build_app.sh
```

编译产物（`Touch-Tab.app`、`Touch-Tab.dmg`、`Touch-Tab.zip`）将输出至 `build/` 目录。如需指定最低系统部署版本，可运行 `DEPLOYMENT_TARGET=27.0 ./build_app.sh`。

---

<p align="center">
  <sub>基于 <a href="https://github.com/ris58h/Touch-Tab">ris58h/Touch-Tab</a> 改进 · 由 <a href="https://github.com/Shell-human">Shell-human</a> 维护 · <a href="LICENSE">MIT License</a></sub>
</p>
