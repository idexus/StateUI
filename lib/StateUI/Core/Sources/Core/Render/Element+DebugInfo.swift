// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Element {
    /// Why this view is being described, and how often. This library's own.
    ///
    ///     Text(debugInfo())
    ///
    /// Answers the view's name, how many times the closure this is written in has
    /// been described, and which state this description is for -
    /// `"PlacedSample: 3 builds, for grabbing"`. A view described because an ancestor
    /// was says `with its parent`. Reading it causes no render; outside a body it
    /// says nothing is being described.
    ///
    /// - Returns: what is being described here, how often, and why.
    public func debugInfo() -> String {
        BuildScope.sentence()
    }
}
