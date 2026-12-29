import Cocoa
import Observation
import os
import ServiceManagement

private let swipeLogger = Logger(
    subsystem: Bundle.main.bundleIdentifier ?? "shellhuman.TouchTab",
    category: "SwipeManager"
)

// MARK: - Accessibility Settings Helper

@MainActor
enum AccessibilitySettings {
    private static let privacyURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
    )

    static func open() {
        guard let url = privacyURL else { return }
        NSWorkspace.shared.open(url)
    }
}

// MARK: - App Switcher (Keyboard Event Emitter)

/// Emits synthetic Cmd+Tab / Cmd+Shift+Tab keyboard events to drive the macOS App Switcher.
@MainActor
enum AppSwitcher {
    private static let keyboardEventSource = CGEventSource(stateID: .hidSystemState)
    private static let tabKey: CGKeyCode = 0x30
    private static let leftCommandKey: CGKeyCode = 0x37

    /// Releases the Command key to confirm the current App Switcher selection.
    static func selectInAppSwitcher() {
        postKeyEvent(key: leftCommandKey, down: false)
    }

    /// Sends Cmd+Tab to move forward in the App Switcher.
    static func cmdTab() {
        postKeyEvent(key: tabKey, down: true, flags: .maskCommand)
        postKeyEvent(key: tabKey, down: false, flags: .maskCommand)
    }

    /// Sends Cmd+Shift+Tab to move backward in the App Switcher.
    static func cmdShiftTab() {
        postKeyEvent(key: tabKey, down: true, flags: [.maskCommand, .maskShift])
        postKeyEvent(key: tabKey, down: false, flags: [.maskCommand, .maskShift])
    }

    private static func postKeyEvent(key: CGKeyCode, down: Bool, flags: CGEventFlags = []) {
        guard let event = CGEvent(keyboardEventSource: keyboardEventSource, virtualKey: key, keyDown: down) else {
            return
        }
        event.flags = flags
        event.post(tap: .cghidEventTap)
    }
}

// MARK: - Inline 3-Touch Position Cache

/// Fixed-capacity inline storage for up to 3 active trackpad touches.
/// Eliminates heap-allocated Dictionary storage, `AnyHashable` boxing, and dynamic casts on the 120Hz event hot path.
private struct TouchPositionCache {
    private struct Entry {
        var id: any NSCopying & NSObjectProtocol
        var x: Double
        var y: Double
    }

    private var e0: Entry?
    private var e1: Entry?
    private var e2: Entry?

    mutating func removeAll() {
        e0 = nil
        e1 = nil
        e2 = nil
    }

    func position(for identity: any NSCopying & NSObjectProtocol) -> (x: Double, y: Double)? {
        if let e = e0, e.id.isEqual(identity) { return (e.x, e.y) }
        if let e = e1, e.id.isEqual(identity) { return (e.x, e.y) }
        if let e = e2, e.id.isEqual(identity) { return (e.x, e.y) }
        return nil
    }

    mutating func append(id: any NSCopying & NSObjectProtocol, x: Double, y: Double) {
        let entry = Entry(id: id, x: x, y: y)
        if e0 == nil {
            e0 = entry
        } else if e1 == nil {
            e1 = entry
        } else if e2 == nil {
            e2 = entry
        }
    }
}

// MARK: - Swipe Manager (Gesture → App Switch)

/// Intercepts 3-finger trackpad gestures via a CGEvent tap and translates them into App Switcher commands.
///
/// **Threading model**: The event tap RunLoop source is attached explicitly to `CFRunLoopGetMain()`,
/// so all callbacks execute on the main thread and satisfy `@MainActor` isolation.
@MainActor
enum SwipeManager {
    private static let gestureEventTypeRawValue = UInt32(NSEvent.EventType.gesture.rawValue)

    // Plain cached settings values to avoid `@Observable` tracking overhead on the 120Hz hot path.
    private static var accVelXThreshold: Double = DefaultSettings.baseAccVelXThreshold
    private static var appSwitcherUIDelay: Double = DefaultSettings.appSwitcherUIDelay
    private static var effectiveAccelScale: Double = DefaultSettings.accelSpeedScale * DefaultSettings.gestureAcceleration

    private static var eventTap: CFMachPort?
    /// Running sum of horizontal velocity, reset after each threshold crossing or finger-count change.
    private static var accVelX: Double = 0
    private static var prevTouches = TouchPositionCache()
    /// Whether any 3-finger tracking state is currently populated.
    private static var isTracking = false
    /// Monotonic event timestamp of the first threshold crossing in the current gesture sequence.
    private static var startTime: TimeInterval?
    /// Timestamp of the last processed touch event for frame-rate independent velocity calculations.
    private static var lastEventTimestamp: TimeInterval?

    static func updateSettings(sensitivity: Double, delay: Double, acceleration: Double) {
        let clamped = min(
            max(sensitivity, DefaultSettings.swipeSensitivityRange.lowerBound),
            DefaultSettings.swipeSensitivityRange.upperBound
        )
        // Linear symmetric mapping around 1.0x:
        // 0.2x → 0.081 (slower), 1.0x → 0.045 (exact default), 1.8x → 0.009 (faster)
        accVelXThreshold = DefaultSettings.baseAccVelXThreshold * (2.0 - clamped)
        appSwitcherUIDelay = delay
        effectiveAccelScale = DefaultSettings.accelSpeedScale * acceleration
    }

    static func start() {
        guard eventTap == nil else {
            swipeLogger.debug("SwipeManager is already started")
            return
        }
        Settings.shared.syncToSwipeManager()
        swipeLogger.debug("SwipeManager starting")
        eventTap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: NSEvent.EventTypeMask.gesture.rawValue,
            callback: { _, type, cgEvent, _ in
                let swallow = MainActor.assumeIsolated {
                    SwipeManager.shouldSwallowEvent(type, cgEvent: cgEvent)
                }
                return swallow ? nil : Unmanaged.passUnretained(cgEvent)
            },
            userInfo: nil
        )
        guard let eventTap else {
            swipeLogger.error("SwipeManager couldn't create event tap")
            showAccessibilityAlert()
            return
        }

        let runLoopSource = CFMachPortCreateRunLoopSource(nil, eventTap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: eventTap, enable: true)
    }

    private static func showAccessibilityAlert() {
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                let alert = NSAlert()
                alert.messageText = NSLocalizedString("Accessibility Permission Required", comment: "Alert title when event tap creation fails")
                alert.informativeText = NSLocalizedString("Touch-Tab needs Accessibility permission to detect trackpad gestures. Please authorize it in System Settings.", comment: "Alert body explaining why AX permission is needed")
                alert.alertStyle = .warning
                alert.addButton(withTitle: NSLocalizedString("Open System Settings", comment: "Button to open System Settings > Accessibility"))
                alert.addButton(withTitle: NSLocalizedString("Cancel", comment: "Button to dismiss the alert"))

                if alert.runModal() == .alertFirstButtonReturn {
                    AccessibilitySettings.open()
                }
            }
        }
    }

    private static func shouldSwallowEvent(_ eventType: CGEventType, cgEvent: CGEvent) -> Bool {
        if eventType.rawValue == gestureEventTypeRawValue {
            return autoreleasepool {
                guard let nsEvent = NSEvent(cgEvent: cgEvent) else { return false }
                return touchEventHandler(nsEvent)
            }
        }

        if eventType == .tapDisabledByUserInput || eventType == .tapDisabledByTimeout {
            swipeLogger.notice("SwipeManager tap disabled (type=\(eventType.rawValue)); re-enabling")
            if let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
            }
        }
        return false
    }

    private static func touchEventHandler(_ nsEvent: NSEvent) -> Bool {
        let touches = nsEvent.allTouches()
        let count = touches.count
        guard count > 0 else { return false }

        // Fast path: 99%+ of trackpad gesture events (1/2/4-finger scroll, pinch, spaces)
        // arrive while idle — skip phase scanning and state resets entirely.
        if count != 3 && startTime == nil && !isTracking {
            return false
        }

        let allInactive = touches.allSatisfy { touch in
            let phase = touch.phase
            return phase == .ended || phase == .cancelled
        }
        let touchesCount = allInactive ? 0 : count

        switch touchesCount {
        case 2:
            if isTracking {
                clearEventState()
            }
            return false
        case 3:
            return processThreeFingers(touches: touches, eventTimestamp: nsEvent.timestamp)
        default:
            processOtherFingers()
            return false
        }
    }

    private static func processThreeFingers(touches: Set<NSTouch>, eventTimestamp: TimeInterval) -> Bool {
        isTracking = true
        guard let velX = horizontalSwipeVelocityAndUpdate(touches: touches) else {
            return false
        }

        // Calculate time delta since the last event to achieve frame-rate independence.
        let dt: Double
        if let lastTime = lastEventTimestamp {
            dt = max(eventTimestamp - lastTime, 0.001) // Safeguard against division by zero
        } else {
            dt = 0.0166 // Assume standard 16.6ms (60Hz) frame interval for the first sample
        }
        lastEventTimestamp = eventTimestamp

        // Calculate speed in normalized coordinate units per second (independent of frame rate).
        let speed = abs(velX) / dt
        let dynamicMultiplier = 1.0 + (speed * effectiveAccelScale)
        accVelX += velX * dynamicMultiplier
        if abs(accVelX) < accVelXThreshold {
            return true
        }

        if let initialTime = startTime {
            if eventTimestamp - initialTime < appSwitcherUIDelay {
                resetAccumulator()
                return true
            }
        } else {
            startTime = eventTimestamp
        }

        startOrContinueGesture()
        resetAccumulator()
        return true
    }

    private static func processOtherFingers() {
        guard startTime != nil else {
            if isTracking {
                clearEventState()
            }
            return
        }
        endGesture()
        clearEventState()
        startTime = nil
    }

    private static func resetAccumulator() {
        accVelX = 0
    }

    /// Clears velocity and touch tracking data without resetting `startTime`.
    /// `startTime` is intentionally preserved so that `processOtherFingers()` can
    /// detect an in-progress gesture and release the Cmd key (3→2→0 finger path).
    private static func clearEventState() {
        accVelX = 0
        prevTouches.removeAll()
        lastEventTimestamp = nil
        isTracking = false
    }

    private static func startOrContinueGesture() {
        if accVelX < 0 {
            AppSwitcher.cmdShiftTab()
        } else {
            AppSwitcher.cmdTab()
        }
    }

    private static func endGesture() {
        AppSwitcher.selectInAppSwitcher()
    }

    // MARK: Touch Velocity Calculation

    /// Computes average horizontal swipe velocity and updates cached touch positions in a single pass.
    /// Returns `nil` if fingers are moving in different directions or if vertical movement dominates.
    private static func horizontalSwipeVelocityAndUpdate(touches: Set<NSTouch>) -> Double? {
        var allRight = true
        var allLeft = true
        var sumVelX: Double = 0
        var sumVelY: Double = 0
        var nextTouches = TouchPositionCache()

        for touch in touches {
            let id = touch.identity
            let position = touch.normalizedPosition
            let x = Double(position.x)
            let y = Double(position.y)

            if let prev = prevTouches.position(for: id) {
                let velX = x - prev.x
                let velY = y - prev.y
                if velX < 0 { allRight = false }
                if velX > 0 { allLeft = false }
                sumVelX += velX
                sumVelY += velY
            }

            let phase = touch.phase
            if phase != .ended && phase != .cancelled {
                nextTouches.append(id: id, x: x, y: y)
            }
        }

        prevTouches = nextTouches

        guard allRight || allLeft else { return nil }
        guard abs(sumVelX) > abs(sumVelY) else { return nil }

        return sumVelX / Double(touches.count)
    }
}

// MARK: - Default Settings Constants

enum DefaultSettings {
    /// Physical swipe threshold corresponding to 1.0x sensitivity (preserves original default feel).
    static let baseAccVelXThreshold: Double = 0.045
    /// Default user-facing swipe sensitivity multiplier (1.0x = baseline; higher = faster trigger).
    static let swipeSensitivity: Double = 1.0
    /// Allowed symmetric range for user-facing swipe sensitivity (1.0x dead-center).
    static let swipeSensitivityRange: ClosedRange<Double> = 0.2...1.8
    /// Default debounce delay between consecutive app switches (150ms dead-center of 0...300ms).
    static let appSwitcherUIDelay: Double = 0.150
    /// Default gesture acceleration factor (1.0x dead-center of 0.0...2.0).
    static let gestureAcceleration: Double = 1.0
    /// Allowed symmetric range for gesture acceleration.
    static let gestureAccelerationRange: ClosedRange<Double> = 0.0...2.0
    /// Whether the menu bar icon is visible by default.
    static let showMenuBarIcon = true
    /// Scales normalized speed (units/second) into a perceivable acceleration range.
    static let accelSpeedScale: Double = 0.29
}

// MARK: - Persisted Settings

@MainActor
@Observable
final class Settings {
    static let shared = Settings()

    /// User-facing swipe sensitivity multiplier (1.0x = default 0.045 threshold; higher = more sensitive).
    var swipeSensitivity: Double {
        didSet {
            guard swipeSensitivity != oldValue else { return }
            UserDefaults.standard.set(swipeSensitivity, forKey: "swipeSensitivity")
            syncToSwipeManager()
        }
    }

    /// Debounce interval (seconds) between consecutive app switches.
    var appSwitcherUIDelay: Double {
        didSet {
            guard appSwitcherUIDelay != oldValue else { return }
            UserDefaults.standard.set(appSwitcherUIDelay, forKey: "appSwitcherUIDelay")
            syncToSwipeManager()
        }
    }

    /// Multiplier for dynamic gesture acceleration (0 = linear, higher = more aggressive).
    var gestureAcceleration: Double {
        didSet {
            guard gestureAcceleration != oldValue else { return }
            UserDefaults.standard.set(gestureAcceleration, forKey: "gestureAcceleration")
            syncToSwipeManager()
        }
    }

    /// Whether the app should launch automatically at login.
    var isLaunchAtLoginEnabled: Bool {
        didSet {
            guard isLaunchAtLoginEnabled != oldValue else { return }
            let service = SMAppService.mainApp
            do {
                if isLaunchAtLoginEnabled {
                    if service.status != .enabled { try service.register() }
                } else {
                    if service.status == .enabled { try service.unregister() }
                }
            } catch {
                swipeLogger.error("Failed to set launch status: \(error.localizedDescription)")
                // Sync back to the actual system state without re-triggering didSet.
                let actual = service.status == .enabled
                if actual != isLaunchAtLoginEnabled {
                    isLaunchAtLoginEnabled = actual
                }
            }
        }
    }

    /// Whether the status bar icon is visible.
    var showMenuBarIcon: Bool {
        didSet {
            guard showMenuBarIcon != oldValue else { return }
            UserDefaults.standard.set(showMenuBarIcon, forKey: "showMenuBarIcon")
        }
    }

    private init() {
        // 1. Run one-time migrations before registering defaults so `object(forKey:)` only sees persisted values.
        if UserDefaults.standard.object(forKey: "gestureAcceleration") == nil,
           let oldVal = UserDefaults.standard.object(forKey: "velocityMultiplier") as? Double {
            let clamped = min(
                max(oldVal, DefaultSettings.gestureAccelerationRange.lowerBound),
                DefaultSettings.gestureAccelerationRange.upperBound
            )
            UserDefaults.standard.set(clamped, forKey: "gestureAcceleration")
            UserDefaults.standard.removeObject(forKey: "velocityMultiplier")
        }

        if UserDefaults.standard.object(forKey: "swipeSensitivity") == nil,
           let oldThreshold = UserDefaults.standard.object(forKey: "accVelXThreshold") as? Double,
           oldThreshold > 0 {
            let raw = 2.0 - (oldThreshold / DefaultSettings.baseAccVelXThreshold)
            let rounded = (raw * 10.0).rounded() / 10.0
            let clamped = min(
                max(rounded, DefaultSettings.swipeSensitivityRange.lowerBound),
                DefaultSettings.swipeSensitivityRange.upperBound
            )
            UserDefaults.standard.set(clamped, forKey: "swipeSensitivity")
            UserDefaults.standard.removeObject(forKey: "accVelXThreshold")
        }

        // 2. Register defaults so all keys have a clean baseline
        UserDefaults.standard.register(defaults: [
            "swipeSensitivity": DefaultSettings.swipeSensitivity,
            "appSwitcherUIDelay": DefaultSettings.appSwitcherUIDelay,
            "gestureAcceleration": DefaultSettings.gestureAcceleration,
            "showMenuBarIcon": DefaultSettings.showMenuBarIcon
        ])

        // 3. Load persisted values (clamped to current slider ranges)
        let savedSens = UserDefaults.standard.double(forKey: "swipeSensitivity")
        self.swipeSensitivity = min(
            max(savedSens, DefaultSettings.swipeSensitivityRange.lowerBound),
            DefaultSettings.swipeSensitivityRange.upperBound
        )
        self.appSwitcherUIDelay = UserDefaults.standard.double(forKey: "appSwitcherUIDelay")
        let savedAccel = UserDefaults.standard.double(forKey: "gestureAcceleration")
        self.gestureAcceleration = min(
            max(savedAccel, DefaultSettings.gestureAccelerationRange.lowerBound),
            DefaultSettings.gestureAccelerationRange.upperBound
        )
        self.showMenuBarIcon = UserDefaults.standard.bool(forKey: "showMenuBarIcon")
        self.isLaunchAtLoginEnabled = SMAppService.mainApp.status == .enabled

        syncToSwipeManager()
    }

    func syncToSwipeManager() {
        SwipeManager.updateSettings(
            sensitivity: swipeSensitivity,
            delay: appSwitcherUIDelay,
            acceleration: gestureAcceleration
        )
    }

    func resetToDefaults() {
        swipeSensitivity = DefaultSettings.swipeSensitivity
        appSwitcherUIDelay = DefaultSettings.appSwitcherUIDelay
        gestureAcceleration = DefaultSettings.gestureAcceleration
        showMenuBarIcon = DefaultSettings.showMenuBarIcon
    }
}
