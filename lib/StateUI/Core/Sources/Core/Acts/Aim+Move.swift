// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Aim {
    /// Sends one property of the aimed view to `value`, and answers the movement at once: `result()` waits
    /// for how it ends.
    ///
    ///     let width = try panel.move(\.width, to: 200, .eased(.milliseconds(260)))
    ///     guard case .reached = try await width.result() else { return }
    ///
    /// Where the view says the property by description, the target is the view's own: it stands over the
    /// description until that says something else, and goes with the view; a motion left out of the call is
    /// the one the view's `.motion` says for that property. Where a state drives the property - `.width($width)`
    /// - the movement is the state's: its destination is written, as the program's, and every view showing the
    /// state travels with it under the rule declared for the binding. `.none` puts the property there at once.
    /// A later movement of the same property supersedes this one.
    ///
    /// - Parameters:
    ///   - key: the property, a key of `PresentationKeys`.
    ///   - value: where it goes.
    ///   - motion: how it moves there; left out, the view's own rule - the binding's, where a state drives
    ///     the property.
    /// - Returns: the movement. One refused before anything was written has ended already, as `.notStarted`:
    ///   the host does not realize the property on that view, the state refuses the destination or has no
    ///   way back to its sources, or nothing stands behind a property that moves only through a state.
    /// - Throws: where the aim is on no view or on two, where its view left, and `CancellationError` in a
    ///   run that was superseded.
    @discardableResult
    public func move<Value>(
        _ key: KeyPath<PresentationKeys<Target>, MovingKey<Value>>, to value: Value, _ motion: Motion = .inherited
    ) throws -> MotionRun {
        try Renderer.shared.move(aimedThrough: box, PresentationKeys<Target>()[keyPath: key], to: value, under: motion)
    }

    /// Stops the movement of one property of the aimed view where the view shows it; the movement ends
    /// `.stopped`, and the property stands there. Where a state drives the property the state takes that
    /// value first, and every view showing it stops with it. Nothing happens, and nothing is written, where
    /// no movement of it is under way.
    ///
    /// - Parameter key: the property, a key of `PresentationKeys`.
    /// - Throws: where the aim is on no view or on two, where its view left, where the state driving the
    ///   property refuses the value it stands at or is a conversion's result with no way back - the movement
    ///   goes on - and `CancellationError` in a run that was superseded.
    public func stop<Value>(_ key: KeyPath<PresentationKeys<Target>, MovingKey<Value>>) throws {
        try Renderer.shared.stop(aimedThrough: box, PresentationKeys<Target>()[keyPath: key])
    }
}
