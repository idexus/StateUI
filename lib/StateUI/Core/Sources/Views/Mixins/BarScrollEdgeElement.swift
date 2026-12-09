// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The edge of the bar over what an arrangement shows: how its pages' rows show as they pass under it.
///
///     NavigationStack($path) { … } destination: { route in … }
///         .barScrollEdge(.hard)
public protocol BarScrollEdgeElement: PropertyContainer {}

extension BarScrollEdgeElement {
    /// `barScrollEdge` from a state, `$x`: the host shows each new edge as it stands.
    public func barScrollEdge(_ state: Binding<ScrollEdgeTreatment>) -> Modified {
        twin(BarScrollEdgeElementContract.barScrollEdge, by: state)
    }

    /// How what scrolls under the bar shows at its edge: `.automatic` unless said - the platform's own, and where
    /// it draws none a blur that shows only while something passes under the bar - `.hard`, the rows cut off at the
    /// bar on every platform, or `.none`.
    ///
    ///     .barScrollEdge(.hard)
    public func barScrollEdge(_ value: ScrollEdgeTreatment) -> Modified {
        setValue(BarScrollEdgeElementContract.barScrollEdge, value)
    }
}
