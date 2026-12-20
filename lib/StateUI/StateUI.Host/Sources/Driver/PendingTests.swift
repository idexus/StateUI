// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The selected bodies awaiting one callback per title, in registration order.
/// Design: docs/design/tooling/repository.md#the-android-hosts-suite
@_spi(Host) public struct PendingTests<Body> {
    private var items: ArraySlice<(title: String, body: Body)> = []

    /// The titles to send to the runner.
    public var titles: [String] { items.map(\.title) }

    /// Starts an empty plan.
    public init() {}

    /// Adds one selected test or conformance part.
    public mutating func append(_ title: String, _ body: Body) {
        items.append((title, body))
    }

    /// Consumes the next body only for its exact title.
    public mutating func take(_ title: String) -> Body? {
        guard let next = items.first, next.title.utf8.elementsEqual(title.utf8) else { return nil }
        items.removeFirst()
        if items.isEmpty { items = [] }
        return next.body
    }
}
