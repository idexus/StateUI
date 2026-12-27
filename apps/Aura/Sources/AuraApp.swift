// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

public struct AuraApp: Application {
    @Environment(\.application) private var application
    public init() {
        application.theme = .dark
        application.styles = AppStyles.sheet
    }
    public var body: some Scene {
        WindowGroup { MainPage() }
    }
}
