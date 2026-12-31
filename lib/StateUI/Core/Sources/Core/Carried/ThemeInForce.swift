// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Design: docs/design/core/state.md#themed-colors-on-a-carried-state

/// What a value is laid for the host in: the theme and the accent.
struct ThemeInForce: Sendable, Equatable {
    var theme: Theme
    var accent: Color
    /// The color the platform writes words in, a pair for the two themes.
    var text: Color

    /// Whether the theme is the dark one.
    var isDark: Bool { theme == .dark }

    /// The system's color `system` as it stands in this theme.
    func color(of system: Color.SystemColor) -> Color {
        switch system {
        case .accent: accent
        case .text: text
        }
    }

    /// The application's, as it stands - read without making anybody its reader.
    @MainActor static var current: ThemeInForce {
        StandardEnvironment.application.info.themeInForce
    }

    /// Where none is handed: the light half, the application's first accent.
    static let standard = ThemeInForce(
        theme: .light, accent: ApplicationInfo.standardAccent, text: Color(light: .black, dark: .white))
}

/// A value whose carried form follows the theme or accent.
protocol ThemedValue {
    var wearsTheTheme: Bool { get }

    /// The value's lanes in `theme`.
    func carried(wearing theme: ThemeInForce) -> CarriedForm
}

extension CarriedValue {
    /// The value's lanes in `theme`: its own, unless it turns with the theme.
    func carried(in theme: ThemeInForce) -> CarriedForm {
        (self as? any ThemedValue)?.carried(wearing: theme) ?? carried
    }
}
