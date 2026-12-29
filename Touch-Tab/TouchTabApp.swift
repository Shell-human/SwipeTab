import Cocoa
import Observation
import SwiftUI

// MARK: - Accessibility Permission State

/// Monitors and manages macOS Accessibility (AX) permission status.
@MainActor
@Observable
final class AppState {
    static let shared = AppState()
    var isTrusted = false
    private var permissionTimer: Timer?

    private init() {
        isTrusted = AXIsProcessTrusted()
    }

    /// Requests Accessibility permission with a system prompt dialog.
    /// Polls every second until granted, then invokes `completion` on the main thread.
    func requestPermission(completion: @escaping @MainActor () -> Void) {
        permissionTimer?.invalidate()
        if isProcessTrustedWithPrompt() {
            isTrusted = true
            completion()
        } else {
            isTrusted = false
            let timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self, AXIsProcessTrusted() else { return }
                    self.isTrusted = true
                    self.permissionTimer?.invalidate()
                    self.permissionTimer = nil
                    completion()
                }
            }
            timer.tolerance = 0.2
            permissionTimer = timer
        }
    }

    private func isProcessTrustedWithPrompt() -> Bool {
        // Use the documented AXUIElement option key string directly because
        // `kAXTrustedCheckOptionPrompt` is imported as a non-const C global in Swift 6.
        return AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }
}

// MARK: - Preferences Window

/// Manages a single Preferences window instance, creating it lazily and cleaning up on close.
/// SwiftUI's runtime is only initialized when this window is first opened.
/// Temporarily promotes the app to `.regular` while the window is open (visible in Dock & Cmd+Tab),
/// then returns to `.accessory` (silent background agent) once closed.
@MainActor
final class PreferencesWindowController: NSObject, NSWindowDelegate {
    static let shared = PreferencesWindowController()
    private var window: NSWindow?

    func show() {
        if NSApp.activationPolicy() != .regular {
            NSApp.setActivationPolicy(.regular)
        }
        if window == nil {
            let controller = NSHostingController(rootView: AboutView())
            let w = NSWindow(contentViewController: controller)
            w.styleMask = [.closable, .titled]
            w.title = ""
            w.isReleasedWhenClosed = false
            w.collectionBehavior.insert(.moveToActiveSpace)
            w.delegate = self
            w.center()
            self.window = w
        }
        guard let window else { return }
        NSApp.activate(ignoringOtherApps: true)
        window.orderFrontRegardless()
        window.makeKeyAndOrderFront(nil)

        // When triggered from a right-click NSStatusItem menu or transitioning from
        // `.accessory` to `.regular`, macOS may restore the previously active app as menu
        // tracking tears down; re-assert focus on the next runloop turn if needed.
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                guard let window = self?.window, window.isVisible else { return }
                if !NSApp.isActive || !window.isKeyWindow {
                    NSApp.activate(ignoringOtherApps: true)
                    window.orderFrontRegardless()
                    window.makeKeyAndOrderFront(nil)
                }
            }
        }
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
        if NSApp.activationPolicy() != .accessory {
            NSApp.setActivationPolicy(.accessory)
        }
    }
}

// MARK: - App Delegate

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusBarItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMainMenu()
        AppState.shared.requestPermission {
            SwipeManager.start()
        }

        observeSettings()
        observeAppState()
        updateStatusBarItemVisibility()

        // Auto-open Preferences on launch if not started as a login item
        if !isLaunchedAsLoginItem {
            openPreferences()
        }
    }

    /// Minimal menu bar for when the Preferences window promotes the app to `.regular` policy,
    /// enabling standard ⌘W (close window) and ⌘Q (quit) keyboard shortcuts.
    private func setupMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        let quitItem = NSMenuItem(
            title: NSLocalizedString("Quit", comment: "Menu bar item to quit the application"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        appMenu.addItem(quitItem)
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(NSMenuItem(title: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        NSApp.mainMenu = mainMenu
    }

    private var isLaunchedAsLoginItem: Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent else {
            return false
        }
        return event.eventID == kAEOpenApplication &&
               event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openPreferences()
        return true
    }

    private func observeAppState() {
        withObservationTracking {
            _ = AppState.shared.isTrusted
        } onChange: { [weak self] in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.updateStatusIcon()
                    self.observeAppState()
                }
            }
        }
    }

    private func observeSettings() {
        withObservationTracking {
            _ = Settings.shared.showMenuBarIcon
        } onChange: { [weak self] in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.updateStatusBarItemVisibility()
                    self.observeSettings()
                }
            }
        }
    }

    private func updateStatusBarItemVisibility() {
        if Settings.shared.showMenuBarIcon {
            if statusBarItem == nil {
                createStatusBarItem()
            }
        } else if let item = statusBarItem {
            NSStatusBar.system.removeStatusItem(item)
            statusBarItem = nil
        }
    }

    private func createStatusBarItem() {
        statusBarItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        let menu = NSMenu()
        statusBarItem?.menu = menu

        updateStatusIcon()
    }

    private func updateStatusIcon() {
        guard let item = statusBarItem else { return }
        let image = Self.makeVectorStatusBarIcon(showWarning: !AppState.shared.isTrusted)
        item.button?.image = image
        rebuildMenu()
    }

    /// Renders a resolution-independent CoreGraphics vector template icon (22×22pt)
    /// so it stays razor-sharp at 1x, 2x, 3x, and fractional scaled Retina displays.
    private static func makeVectorStatusBarIcon(showWarning: Bool) -> NSImage {
        let size = NSSize(width: 22, height: 22)
        let image = NSImage(size: size, flipped: false) { _ in
            guard let cg = NSGraphicsContext.current?.cgContext else { return false }
            cg.setShouldAntialias(true)
            cg.setAllowsAntialiasing(true)

            // Two overlapping rounded app cards matching AppIcon's Liquid Glass silhouette
            // (18.5 × 14.5 pt optical footprint centered in 22 × 22 pt canvas).
            let backRect = CGRect(x: 1.75, y: 7.75, width: 13.0, height: 10.5)
            let frontRect = CGRect(x: 7.25, y: 3.75, width: 13.0, height: 10.5)
            let cornerRadius: CGFloat = 2.75

            // 1. Back card (45% translucent frosted glass layer — renders hierarchically via template alpha)
            cg.setFillColor(CGColor(gray: 0, alpha: 0.45))
            cg.addPath(CGPath(roundedRect: backRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil))
            cg.fillPath()

            // 2. Crisp negative-space separation cutout around the front card
            let cutoutRect = frontRect.insetBy(dx: -1.35, dy: -1.35)
            cg.saveGState()
            cg.setBlendMode(.clear)
            cg.addPath(CGPath(roundedRect: cutoutRect, cornerWidth: cornerRadius + 1.1, cornerHeight: cornerRadius + 1.1, transform: nil))
            cg.fillPath()
            cg.restoreGState()

            // 3. Front active card (100% crisp solid foreground)
            cg.setFillColor(CGColor(gray: 0, alpha: 1.0))
            cg.addPath(CGPath(roundedRect: frontRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil))
            cg.fillPath()

            // 4. Optional SF-Symbol-style rounded warning badge when Accessibility permission is missing
            if showWarning {
                drawWarningBadge(in: cg)
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func drawWarningBadge(in cg: CGContext) {
        let top = CGPoint(x: 17.1, y: 10.5)
        let bottomRight = CGPoint(x: 21.3, y: 3.25)
        let bottomLeft = CGPoint(x: 12.9, y: 3.25)
        let center = CGPoint(x: 17.1, y: 5.75)
        let cornerRadius: CGFloat = 1.0

        func roundedTriangle(expand: CGFloat) -> CGMutablePath {
            func outset(_ point: CGPoint) -> CGPoint {
                let dx = point.x - center.x
                let dy = point.y - center.y
                let length = hypot(dx, dy)
                return CGPoint(x: point.x + dx / length * expand, y: point.y + dy / length * expand)
            }
            let p0 = outset(top)
            let p1 = outset(bottomRight)
            let p2 = outset(bottomLeft)
            let r = cornerRadius + expand * 0.45
            let path = CGMutablePath()
            path.move(to: CGPoint(x: (p2.x + p0.x) * 0.5, y: (p2.y + p0.y) * 0.5))
            path.addArc(tangent1End: p0, tangent2End: p1, radius: r)
            path.addArc(tangent1End: p1, tangent2End: p2, radius: r)
            path.addArc(tangent1End: p2, tangent2End: p0, radius: r)
            path.closeSubpath()
            return path
        }

        // Transparent halo cutout
        cg.saveGState()
        cg.setBlendMode(.clear)
        cg.addPath(roundedTriangle(expand: 1.5))
        cg.fillPath()
        cg.restoreGState()

        // Solid warning triangle with crisp exclamation cutout
        cg.saveGState()
        cg.setFillColor(CGColor(gray: 0, alpha: 1.0))
        cg.addPath(roundedTriangle(expand: 0))
        cg.fillPath()

        cg.setBlendMode(.clear)
        let stem = CGPath(roundedRect: CGRect(x: 16.55, y: 5.8, width: 1.1, height: 2.75), cornerWidth: 0.55, cornerHeight: 0.55, transform: nil)
        cg.addPath(stem)
        cg.fillPath()
        let dot = CGPath(ellipseIn: CGRect(x: 16.5, y: 4.15, width: 1.2, height: 1.2), transform: nil)
        cg.addPath(dot)
        cg.fillPath()
        cg.restoreGState()
    }

    private func rebuildMenu() {
        guard let item = statusBarItem, let menu = item.menu else { return }
        menu.removeAllItems()

        if !AppState.shared.isTrusted {
            let warningItem = NSMenuItem(
                title: NSLocalizedString("No Accessibility Access - Authorize...", comment: "Menu bar item shown when AX permission is missing"),
                action: #selector(openPrivacyAccessibility),
                keyEquivalent: ""
            )
            warningItem.target = self
            menu.addItem(warningItem)
            menu.addItem(NSMenuItem.separator())
        }

        let prefsItem = NSMenuItem(
            title: NSLocalizedString("Preferences...", comment: "Menu bar item to open the Preferences window"),
            action: #selector(openPreferences),
            keyEquivalent: ""
        )
        prefsItem.target = self
        menu.addItem(prefsItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(
            title: NSLocalizedString("Quit", comment: "Menu bar item to quit the application"),
            action: #selector(quitApp),
            keyEquivalent: ""
        )
        quitItem.target = self
        menu.addItem(quitItem)
    }

    @objc private func openPrivacyAccessibility() {
        AccessibilitySettings.open()
    }

    @objc private func openPreferences() {
        PreferencesWindowController.shared.show()
    }

    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}

// MARK: - Pure AppKit Entry Point

/// Launches AppKit directly without initializing the SwiftUI App scene graph on startup.
/// Reduces idle background memory footprint by ~33% when running silently at login.
@main
@MainActor
enum TouchTabApp {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) {
            app.run()
        }
    }
}

// MARK: - Bundle Helpers

extension Bundle {
    /// Returns the user-facing display name, falling back through CFBundleName to a hardcoded default.
    var displayName: String {
        object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? "Touch-Tab"
    }
    var version: String { object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }
}
