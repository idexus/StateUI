// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension WebDriver {
    /// A click the driver did not make: the element it was to click stands outside the window, or something else
    /// stands at its middle, where no user's click reaches it. It is no ability a driver lacks, so the case that
    /// asked for the click fails by it.
    /// Design: docs/design/platforms/web/runtime.md#the-conformance-run
    struct MissedAim: Error, CustomStringConvertible {
        /// The element, where its middle stands in the window, and what stands there.
        let missed: String

        var description: String { "the click's aim never landed: \(missed)" }
    }
}
