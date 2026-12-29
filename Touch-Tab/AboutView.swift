import SwiftUI

struct AboutView: View {
    private var settings = Settings.shared
    private var appState = AppState.shared

    var body: some View {
        @Bindable var settings = settings
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {

                // Header / App Info (Centered)
                HStack {
                    Spacer()
                    VStack(alignment: .center, spacing: 4) {
                        Text(Bundle.main.displayName)
                            .font(.system(size: 15, weight: .bold))
                        Text(String(format: NSLocalizedString("Version %@", comment: "App version label, %@ is the version number"), Bundle.main.version))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(.bottom, 4)

                Divider()

                // Warning Banner if not trusted
                if !appState.isTrusted {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                                .imageScale(.small)
                            Text(NSLocalizedString("Accessibility Access Required", comment: "Warning banner title when AX permission is missing"))
                                .font(.system(size: 11, weight: .bold))
                        }
                        Text(NSLocalizedString("Please authorize Touch-Tab in System Settings to enable trackpad gesture switching.", comment: "Warning banner description explaining how to grant permission"))
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                        Button(NSLocalizedString("Open System Settings", comment: "Button to open System Settings > Accessibility")) {
                            AccessibilitySettings.open()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.1))
                    .clipShape(.rect(cornerRadius: 6))

                    Divider()
                }

                // Settings Sliders
                VStack(alignment: .leading, spacing: 12) {
                    Text(NSLocalizedString("Preferences", comment: "Section title for the settings area"))
                        .font(.system(size: 13, weight: .semibold))

                    // Toggle Options
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle(NSLocalizedString("Launch at Login", comment: "Toggle to enable/disable launch at login"), isOn: $settings.isLaunchAtLoginEnabled)
                            .font(.system(size: 12))
                        Toggle(NSLocalizedString("Show Icon in Menu Bar", comment: "Toggle to show/hide the status bar icon"), isOn: $settings.showMenuBarIcon)
                            .font(.system(size: 12))
                    }
                    .padding(.bottom, 4)

                    Divider()

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(NSLocalizedString("Swipe Sensitivity", comment: "Slider label for swipe trigger sensitivity"))
                                .font(.system(size: 12))
                            Spacer()
                            Text(String(format: "%.1fx", settings.swipeSensitivity))
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        Slider(
                            value: $settings.swipeSensitivity,
                            in: DefaultSettings.swipeSensitivityRange,
                            step: 0.1
                        )
                        HStack {
                            Text(NSLocalizedString("Slower (0.2x)", comment: "Slider min label: lower sensitivity = slower trigger"))
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(NSLocalizedString("Faster (1.8x)", comment: "Slider max label: higher sensitivity = faster trigger"))
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                        }
                    }

                    // Delay Slider
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(NSLocalizedString("Switching Delay", comment: "Slider label for debounce delay between switches"))
                                .font(.system(size: 12))
                            Spacer()
                            Text(String(format: "%.0f ms", settings.appSwitcherUIDelay * 1000))
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        Slider(
                            value: $settings.appSwitcherUIDelay,
                            in: 0.0...0.3,
                            step: 0.025
                        )
                        HStack {
                            Text(NSLocalizedString("Instant (0ms)", comment: "Slider min label: no delay"))
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(NSLocalizedString("Slower (300ms)", comment: "Slider max label: 300ms delay"))
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                        }
                    }

                    // Gesture Acceleration Slider
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(NSLocalizedString("Gesture Acceleration", comment: "Slider label for dynamic swipe speed multiplier"))
                                .font(.system(size: 12))
                            Spacer()
                            Text(String(format: "%.1fx", settings.gestureAcceleration))
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        Slider(
                            value: $settings.gestureAcceleration,
                            in: DefaultSettings.gestureAccelerationRange,
                            step: 0.2
                        )
                        HStack {
                            Text(NSLocalizedString("Linear (0.0x)", comment: "Slider min label: no acceleration"))
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(NSLocalizedString("Maximum (2.0x)", comment: "Slider max label: maximum acceleration"))
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                        }
                    }

                    // Reset Button
                    HStack {
                        Spacer()
                        Button(action: {
                            settings.resetToDefaults()
                        }) {
                            Label(NSLocalizedString("Reset to Defaults", comment: "Button to restore all settings to factory defaults"), systemImage: "arrow.counterclockwise")
                        }
                        .controlSize(.small)
                    }
                    .padding(.top, 4)
                }

                Divider()

                // Footer
                HStack {
                    Spacer()
                    Button(NSLocalizedString("Quit", comment: "Button to terminate the application")) {
                        NSApplication.shared.terminate(nil)
                    }
                    .controlSize(.small)
                }
            }
            .padding(20)
        }
        // Fixed dimensions sized for this utility panel's known content.
        // 470pt fits all controls when AX is granted; 590pt adds room for the warning banner.
        .frame(width: 320, height: appState.isTrusted ? 470 : 590)
    }
}
