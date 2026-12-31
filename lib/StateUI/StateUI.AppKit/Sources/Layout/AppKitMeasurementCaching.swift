// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A StateUI container or text surface that keeps its own measurements.
@MainActor
protocol AppKitMeasurementCaching: AnyObject {
    var measurements: MeasurementCache { get }
}
#endif
