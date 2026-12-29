<div align="center">

<img src="Touch-Tab/Assets.xcassets/AppIcon.appiconset/AppIcon_256x256.png" width="96" height="96" alt="Touch-Tab">

<h1>Touch-Tab</h1>

<p>Switch non-full-screen macOS apps with a three-finger trackpad swipe.</p>

<p>
  <a href="https://github.com/Shell-human/Touch-Tab/releases/latest"><strong>Download</strong></a>
  &nbsp;·&nbsp;
  <a href="README.zh-CN.md">简体中文</a>
  &nbsp;·&nbsp;
  <a href="LICENSE">MIT License</a>
</p>

<p><sub>macOS 14 – 27 &nbsp;·&nbsp; Apple Silicon &nbsp;·&nbsp; Swift 6 &nbsp;·&nbsp; ~160 KB binary &nbsp;·&nbsp; ~10 MB idle RAM</sub></p>

<br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/preview-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="assets/preview-light.png">
  <img src="assets/preview-light.png" alt="Touch-Tab Preferences" width="760">
</picture>

</div>

---

## Overview

Touch-Tab brings fluid three-finger app switching to the macOS trackpad by driving the native `⌘Tab` App Switcher directly from low-level gesture events — without adding a custom HUD, background polling, or feature bloat.

- **Swipe & Hold** — Swipe left or right with three fingers to switch immediately; keep your fingers resting on the trackpad to hold the native App Switcher open and scrub across apps.
- **Tunable Gesture Physics** — Fine-tune swipe sensitivity, switcher delay, and frame-rate-independent acceleration that feels consistent across 60Hz and 120Hz ProMotion displays.
- **Scroll Suppression** — Swallows horizontal three-finger events during switching so underlying windows never scroll by mistake.
- **Quiet by Design** — Runs silently at login without popping up Preferences, lets you hide the menu bar icon completely, and adapts to English and Simplified Chinese automatically.

## Setup

> Requires an **Apple Silicon** Mac running **macOS 14.0 (Sonoma) or later** (built natively against the macOS 27 Golden Gate SDK). For Intel Macs, use the final Universal build at [v2.0](https://github.com/Shell-human/Touch-Tab/releases/tag/v2.0).

1. Download **`Touch-Tab.dmg`** from [Releases](https://github.com/Shell-human/Touch-Tab/releases/latest) and drag **Touch-Tab** into **Applications**.
2. Launch Touch-Tab and grant Accessibility permission in `System Settings → Privacy & Security → Accessibility`.
3. Adjust any conflicting system three-finger trackpad gestures:

| System Setting | Recommended Value | Why |
| --- | --- | --- |
| `Trackpad → More Gestures → Swipe between full-screen apps` | **Off** or **Swipe with four fingers** | Prevents macOS from intercepting three-finger horizontal swipes |
| `Accessibility → Pointer Control → Trackpad Options → Use trackpad for dragging` | Anything other than **Three Finger Drag** | Prevents three-finger swipes from being captured as drags |

<details>
<summary>Upgrading or reopening Preferences when the menu bar icon is hidden</summary>

- **After upgrading**: macOS binds Accessibility grants to an app's code signature. If gestures stop responding after replacing the app, remove the old **Touch-Tab** entry (`−`) in `System Settings → Privacy & Security → Accessibility` and add the new copy (`+`).
- **Menu bar icon hidden**: Re-open **Touch-Tab** from Applications or Spotlight to bring the Preferences window back.

</details>

## Performance

Built to stay invisible in Activity Monitor while running all day:

| Area | Design |
| --- | --- |
| **Gesture Hot Path** | Inline fixed 3-touch value cache (`isEqual:` directly on touch identities), single-pass velocity computation, zero heap allocations, and monotonic `NSEvent.timestamp` debouncing. |
| **Idle Event Bypass** | O(1) short-circuit skips phase inspection and state resets for 99%+ non-three-finger trackpad events (scrolling, pinching, four-finger Spaces), wrapped in `autoreleasepool`. |
| **Memory Footprint** | Pure AppKit `@main` entry point initializes SwiftUI lazily only when Preferences is opened (~10 MB idle RAM vs ~15 MB with a SwiftUI `App` lifecycle). |
| **Release Binary** | Compiled in Swift 6 strict concurrency mode with `-O -whole-module-optimization`, `-dead_strip`, and `strip -x` (~160 KB `arm64` executable). |

## Build from Source

Requires only Apple Command Line Tools (no full Xcode installation needed):

```bash
git clone https://github.com/Shell-human/Touch-Tab.git
cd Touch-Tab
./build_app.sh
```

Artifacts (`Touch-Tab.app`, `Touch-Tab.dmg`, and `Touch-Tab.zip`) are written to `build/`. Override the minimum deployment target with `DEPLOYMENT_TARGET=27.0 ./build_app.sh`.

---

<p align="center">
  <sub>Forked from <a href="https://github.com/ris58h/Touch-Tab">ris58h/Touch-Tab</a> · Maintained by <a href="https://github.com/Shell-human">Shell-human</a> · <a href="LICENSE">MIT License</a></sub>
</p>
