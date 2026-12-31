// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUIToolingProtocol

extension SuiteResult.Status {
    /// The outcome in terminal output and progress messages.
    public var label: String { self == .failed ? "FAILED" : rawValue }
}
