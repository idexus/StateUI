// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// One proportional share, bounded by the slot that receives it.
struct SplitShare {
    let weight: Double
    let minimum: Double
    let maximum: Double

    static func lengths(_ shares: [Self], in room: Double) -> [Double] {
        var result = shares.map(\.minimum)
        var remaining = room
        var free: [Int] = []
        for i in shares.indices {
            if shares[i].weight > 0 { free.append(i) }
            else { remaining -= shares[i].minimum }
        }
        // At each unconstrained trial, the sign of the error identifies which bounds must stay fixed.
        while let scale = free.map({ shares[$0].weight }).max() {
            let total = free.reduce(0.0) { $0 + shares[$1].weight / scale }
            var lower: [Int] = [], upper: [Int] = []
            var used = 0.0
            for i in free {
                let s = shares[i]
                let proposed = remaining * ((s.weight / scale) / total)
                if proposed < s.minimum { lower.append(i) }
                if proposed > s.maximum { upper.append(i) }
                result[i] = min(s.maximum, max(s.minimum, proposed))
                used += result[i]
            }
            if used == remaining { break }
            let fixed = used > remaining ? lower : upper
            guard !fixed.isEmpty else { break }
            remaining -= fixed.reduce(0.0) { $0 + result[$1] }
            let indices = Set(fixed)
            free.removeAll { indices.contains($0) }
        }
        return result
    }
}
