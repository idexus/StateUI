// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// What the device, the application, the user's locale, the battery, the network, the system's theme, the screen and
/// the accessibility settings are, told to the core as the host starts, and again whenever Windows says one changed -
/// the screen reader, which Windows tells no change of, with any other.
/// Design: docs/design/platforms/winui/runtime.md#the-environment
@MainActor
enum WinUIEnvironment {
    /// Tells `core` what the host stands on: what never changes, then what may.
    static func report(to core: CoreLink) {
        if let device = HostDeviceInfo(words: facts(.device), formFactor: .desktop, platform: "Windows") {
            core.setDeviceInfo(device)
        }
        if let application = application() { core.setApplicationInfo(application) }
        reportChanging(to: core)
    }

    /// What the application is: the `stateui.json` its head carries beside the program, else the program's name alone.
    static func application() -> HostApplicationInfo? {
        let application = facts(.application)
        guard application.count == 2 else { return nil }
        return HostApplicationInfo(applicationFile: Array(application[1].utf8))
            ?? HostApplicationInfo(name: application[0], packageName: "", version: "", build: "")
    }

    /// Tells `core` the theme and the accent, the user's locale, the battery, the network and the accessibility
    /// settings, as they stand now.
    static func reportChanging(to core: CoreLink) {
        let theme = facts(.theme)
        core.setTheme(theme.first == "1" ? .dark : .light)
        if theme.count == 4, let accent = UInt32(theme[1]) {
            core.setAccentColor(Color(argb: accent))
        }
        // The words color of each theme (`Color.text`), where the controls' resources hold it.
        for (index, half) in [(2, Theme.light), (3, .dark)] where theme.count == 4 {
            if let words = UInt32(theme[index]), words != 0 { core.setTextColor(Color(argb: words), for: half) }
        }

        if let locale = HostUserLocale(words: facts(.locale)) { core.setUserLocale(locale) }

        let battery = facts(.battery)
        if battery.count == 5 {
            let level = Double(battery[1]) ?? 1
            core.setBatteryInfo(HostBatteryInfo(
                present: battery[0] == "1", level: level, charging: battery[2] == "1", onMains: battery[3] == "1",
                full: level >= 1, saving: battery[4] == "1"))
        }

        let network = facts(.connectivity)
        if network.count == 2 {
            core.setConnectivityInfo(HostConnectivityInfo(
                access: Int32(Double(network[0]) ?? 0), connections: Int32(Double(network[1]) ?? 0)))
        }

        let accessibility = facts(.accessibility)
        if accessibility.count == 4 {
            core.setAccessibilityInfo(HostAccessibilityInfo(
                reducesMotion: accessibility[0] == "1", prefersHigherContrast: accessibility[1] == "1",
                isScreenReaderOn: accessibility[2] == "1", textScale: Double(accessibility[3]) ?? 1))
        }
    }

    /// Tells `core` the screen `window` stands on, as it is turned now.
    static func reportDisplay(to core: CoreLink, window: WinUIWindow) {
        let display = facts(.display, window: window.handle)
        guard display.count == 5 else { return }

        core.setDisplayInfo(HostDisplayInfo(
            width: Double(display[0]) ?? 0, height: Double(display[1]) ?? 0, density: Double(display[2]) ?? 1,
            quarterTurns: Int(Double(display[4]) ?? 0), refreshRate: Double(display[3]) ?? 60))
    }

    /// One group of facts, as the relay reads them.
    private static func facts(_ kind: StateUIFacts, window: StateUIObjectRef? = nil) -> [String] {
        let text = WinUIStrings.read { stateui_winui_facts(kind, window, $0, $1) }
        return text.split(separator: "\u{1F}", omittingEmptySubsequences: false).dropLast().map(String.init)
    }
}
