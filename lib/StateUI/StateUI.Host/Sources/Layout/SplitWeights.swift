// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Converts the physical extents after a drag back into one common scale for all working shares.
struct SplitWeights {
    private let peakExtent: Double
    private let peakWeight: Double

    init(allocation: SplitAllocation, target: [Double], declarations: [ElementID: GridLength]) {
        var effective: [Double] = [], authored: [Double] = [], extents: [Double] = []
        for (i, slot) in allocation.slots.enumerated() {
            guard case .proportional(let weight) = slot.length else { continue }
            effective.append(weight)
            if case .proportional(let declared)? = declarations[slot.id] { authored.append(declared) }
            extents.append(target[i])
        }
        let extent = max(allocation.slack, extents.max() ?? 0)
        peakExtent = extent
        guard extent > 0, extents.contains(where: { $0 > 0 }) else {
            peakWeight = allocation.slack > 0 ? 1 : 0
            return
        }
        let units = effective.contains(where: { $0 > 0 }) ? effective : authored
        let scale = units.max() ?? 1
        let unitSum = scale > 0 ? units.reduce(0.0) { $0 + $1 / scale } : 1
        let extentSum = extents.reduce(0.0) { $0 + $1 / extent }
        peakWeight = min(.greatestFiniteMagnitude, max(scale, .leastNormalMagnitude) * (unitSum / extentSum))
    }

    func weight(for extent: Double) -> Double {
        peakExtent > 0 ? peakWeight * (extent / peakExtent) : 0
    }
}
