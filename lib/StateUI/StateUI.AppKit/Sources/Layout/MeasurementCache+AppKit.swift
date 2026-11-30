// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension MeasurementCache {
    /// The size measured for this offer, in AppKit's units.
    func size(offering width: CGFloat?, height: CGFloat? = nil, measure: () -> NSSize) -> NSSize {
        let size = size(offering: width.map(Double.init), height: height.map(Double.init)) { Size(measure()) }
        return NSSize(width: size.width, height: size.height)
    }
}
#endif
