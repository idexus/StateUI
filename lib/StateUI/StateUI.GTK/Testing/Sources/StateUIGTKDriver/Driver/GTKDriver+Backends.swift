// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@_spi(Host) import StateUIConformance

/// What a backend lets the driver reach on its element's view - a widget of the backend's own, which this driver
/// does not know: a member GTK holds there, an act through it, and what it reaches only past GTK.
/// Design: docs/design/host/conformance.md#a-backends-element
struct GTKBackendDriving {
    /// The element's contract.
    let contract: any ElementContract.Type

    /// What the view holds of a member; nil for a member this does not read.
    let held: @MainActor (PropertyKey, GTKView) -> MemberValue??

    /// Performs an act on the view; false for an act it is not.
    let perform: @MainActor (DriverAction, GTKView) throws -> Bool

    /// What it reaches past GTK, by ability, and why - ✓.
    let byHost: [String: String]
}

extension GTKDriver {
    /// The backends' drivers by their element's node type, which the host's tests add as they register each backend.
    static var backends: [NodeType: GTKBackendDriving] = [:]

    /// What a backend's driver reads of `property` on `element`; nil where no backend's driver reads it.
    func backendHolds(_ property: PropertyKey, on element: MountedElement) -> MemberValue?? {
        guard let backend = Self.backends[element.type], let view = (element.native as? GTKElement)?.view else {
            return nil
        }
        return backend.held(property, view)
    }

    /// What GTK realizes of the backends' elements: each member their registration takes or raises, and each act of
    /// their contracts the backend registered.
    var backendRecords: [HostRecord] {
        HostRegister.records(
            ofBackends: Self.backends.values.map { $0.contract }, in: GTKRegistrations.registry.realization,
            performed: Set(GTKInterop.acts.performers.keys))
    }

    /// Performs `act` through a backend's driver; false where none performs it.
    func backendPerforms(_ act: DriverAction, on element: MountedElement) throws -> Bool {
        guard let backend = Self.backends[element.type], let view = (element.native as? GTKElement)?.view else {
            return false
        }
        return try backend.perform(act, view)
    }
}
