// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Aim {
    /// Sends one property of the aimed view to `value`, and answers the movement at once: `result()` waits
    /// for how it ends.
    ///
    ///     let width = try panel.move(\.width, to: 200, .eased(.milliseconds(260)))
    ///     guard case .reached = try await width.result() else { return }
    ///
    /// The target is the view's own: it stands over what the view's description says of the property until
    /// the description says something else, and goes with the view. A movement left out of the call moves as
    /// the view's `.motion` says its property does; `.none` puts the property there at once. A later movement
    /// of the same property supersedes this one.
    ///
    /// - Parameters:
    ///   - key: the property, a key of `PresentationKeys`.
    ///   - value: where it goes.
    ///   - motion: how it moves there; the view's own rule where left out.
    /// - Returns: the movement. One refused before anything was written has ended already, as
    ///   `.notStarted(.unsupportedProperty)`: the host does not realize the property on that view.
    /// - Throws: where the aim is on no view or on two, where its view left, where a state drives the
    ///   property, and `CancellationError` in a run that was superseded.
    @discardableResult
    public func move<Value>(
        _ key: KeyPath<PresentationKeys<Target>, MovingKey<Value>>, to value: Value, _ motion: Motion = .inherited
    ) throws -> MotionRun {
        try Renderer.shared.move(aimedThrough: box, PresentationKeys<Target>()[keyPath: key], to: value, under: motion)
    }

    /// Stops the movement sent to one property of the aimed view where the view shows it; the movement ends
    /// `.stopped`, and the property stands there. Nothing happens where no movement of it is under way.
    ///
    /// - Parameter key: the property, a key of `PresentationKeys`.
    /// - Throws: where the aim is on no view or on two, where its view left, where a state drives the
    ///   property, and `CancellationError` in a run that was superseded.
    public func stop<Value>(_ key: KeyPath<PresentationKeys<Target>, MovingKey<Value>>) throws {
        try Renderer.shared.stop(aimedThrough: box, PresentationKeys<Target>()[keyPath: key])
    }
}
