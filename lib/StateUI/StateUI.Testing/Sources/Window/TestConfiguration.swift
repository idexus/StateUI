// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

/// Options installed before a test window renders.
@MainActor public struct TestConfiguration {
    /// Explicit geometry. Leave nil for tests independent of window size.
    public var layout: TestLayout?

    /// Ordered service replies. Nil leaves services unavailable.
    public var responses: TestResponses?

    /// Uses the given layout and service replies in a model window.
    public init(layout: TestLayout? = nil, responses: TestResponses? = nil) {
        self.responses = responses
        self.layout = layout
    }
}
