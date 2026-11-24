// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The values an application's own control takes together, as a host's registration hands them over whole: each by
/// its member, as the type its contract declares, and which of them changed.
/// Live values are read on `MainActor`; checking what changed reads only the patch.
/// Keeping these values does not own the control. A value is nil once its element leaves the tree.
///
///     web.applies(WebViewContract.userAgent, WebViewContract.source) { control, values in
///         control.userAgent = values[WebViewContract.userAgent]
///         if values.changed(WebViewContract.source) { control.show(values[WebViewContract.source]) }
///     }
public struct ControlValues<Realized: ElementContract> {
    private let values: ElementValues<Realized>

    /// The values `values` holds, as a control is handed them.
    @_spi(Host) public init(_ values: ElementValues<Realized>) {
        self.values = values
    }

    /// The value of `member`, as the type its contract declares - nil where it is not described.
    @MainActor
    public subscript<Owner: WornContract, Value: HostRepresentable, Capability>(
        _ member: ContractProperty<Owner, Value, Capability>
    ) -> Value? {
        values[member]
    }

    /// Whether `member`'s value changed since the control last took them.
    public func changed<Owner: WornContract, Value: HostRepresentable, Capability>(
        _ member: ContractProperty<Owner, Value, Capability>
    ) -> Bool {
        values.changed(member)
    }
}
