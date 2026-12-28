// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

/// A packing session in each window.
public struct PackLightApp: Application {
    @Environment(\.application) private var application

    /// Installs the application's shared colors and control sizes.
    public init() {
        application.accentColor = Paint.accent
        application.styles = AppStyles.sheet
    }

    /// The launch window and new packing sessions.
    public var body: some Scene {
        WindowGroup { MainPage() }
    }
}
