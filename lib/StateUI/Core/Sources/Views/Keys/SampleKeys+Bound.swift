// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The key of a control over a range: where it stands, on its way too where
/// the state it shows travels.
extension SampleKeys where Target: RangeElement & VisualElement {
    /// Where it stands between its ends.
    public var value: SampleKey<Double> { SampleKey(RangeElementContract.value) }
}

/// The key of a scroller: how far it is scrolled - within its reach, where
/// the state bound to it with `.scrollOffset($offset)` was sent past it.
extension SampleKeys where Target: ScrollViewProperties & VisualElement {
    /// How far its content is scrolled.
    public var scrollOffset: SampleKey<Point> { SampleKey(ScrollViewContract.scrollOffset) }
}

/// The key of a layout placed by parameters: the parameters themselves, in
/// their own type, as the layout shows them.
extension SampleKeys where Target: ParameterizedLayout & VisualElement {
    /// The parameters the layout places its views by.
    public var parameters: SampleKey<Target.Parameters> {
        SampleKey(PlacementLayoutContract.parameters) { numbers in
            let axes = Target.Parameters.axes
            guard numbers.count == axes.count else { return nil }

            var parameters = Target.Parameters()
            for (axis, number) in zip(axes, numbers) { parameters[keyPath: axis] = number }
            return parameters
        }
    }
}
