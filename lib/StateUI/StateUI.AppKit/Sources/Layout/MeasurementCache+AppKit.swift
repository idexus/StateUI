// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension MeasurementCache {
    /// The size measured for `width`, in AppKit's units, measuring only when none is kept.
    func size(offering width: CGFloat?, measure: () -> NSSize) -> NSSize {
        let size = size(offering: width.map(Double.init)) { Size(measure()) }
        return NSSize(width: size.width, height: size.height)
    }
}
#endif
