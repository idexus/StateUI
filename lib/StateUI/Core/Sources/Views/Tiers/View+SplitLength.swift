// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension ViewProperties {
    /// The length of this panel in its enclosing split. A panel takes one share unless told otherwise.
    ///
    /// Use `.automatic` for its natural size, `.fixed(200)` for an exact length, and `.proportional(2)`
    /// for two shares of the remaining room.
    public func splitLength(_ value: GridLength) -> Modified {
        setValue(ViewContract.splitLength, value.validSplitLength)
    }
}

extension View {
    /// The panel's declared length from a state. A change is read when the panel itself is described.
    public func splitLength(_ state: Binding<GridLength>) -> Modified {
        modified { node in
            node.readsWhenDescribed(of: state.storage, writing: ViewContract.splitLength.token) { $0.write(ViewContract.splitLength, state.wrappedValue.validSplitLength) }
        }
    }
}

private extension GridLength {
    var validSplitLength: Self {
        switch self {
        case .fixed(let amount): precondition(amount.isFinite && amount >= 0, "A fixed split length must be finite and nonnegative.")
        case .proportional(let weight): precondition(weight.isFinite && weight > 0, "A proportional split length must be finite and positive.")
        case .automatic: break
        }
        return self
    }
}
