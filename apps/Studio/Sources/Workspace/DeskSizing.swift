import StateUI

/// The declaration of a child along its parent split's axis.
struct DeskSlot: Equatable {
    var length: GridLength = .fill
    var minimum: Double = 0
    var maximum: Double?

    var archive: String {
        let kind: String
        switch length {
        case .automatic: kind = "a"
        case .fixed(let points): kind = "f:" + String(points)
        case .proportional(let share): kind = "p:" + String(share)
        }
        return [kind, String(minimum), maximum.map { String($0) } ?? "-"].joined(separator: ",")
    }
    init(length: GridLength = .fill, minimum: Double = 0, maximum: Double? = nil) {
        self.length = length
        self.minimum = minimum
        self.maximum = maximum
    }
    init?(archive: Substring) {
        let parts = archive.split(separator: ",", omittingEmptySubsequences: false)
        guard parts.count == 3, let minimum = Double(parts[1]), minimum.isFinite, minimum >= 0 else { return nil }
        self.minimum = minimum
        if parts[2] != "-" {
            guard let maximum = Double(parts[2]), maximum.isFinite, maximum >= minimum else { return nil }
            self.maximum = maximum
        }
        if parts[0] == "a" { length = .automatic; return }
        guard let n = Double(parts[0].dropFirst(2)), n.isFinite else { return nil }
        if parts[0].hasPrefix("f:"), n >= 0 { length = .fixed(n) }
        else if parts[0].hasPrefix("p:"), n > 0 { length = .proportional(n) }
        else { return nil }
    }
}

extension DeskArrangement {
    mutating func giveShare(to inserted: Int, from neighbors: [Int], fraction: Double, in branch: Int, along axis: DeskAxis) {
        guard var sizes = nodes[branch]?.sizes else { return }
        var original: [Double] = [], adjusted: [Double] = []
        for id in neighbors {
            guard let slot = nodes[id]?.slot else { continue }
            let key = SplitPanelKey.number(id)
            let current = sizes[panel: key, along: axis.orientation]?.value ?? slot.length
            var declared = slot.length, effective = current
            if case .proportional(let weight) = slot.length {
                original.append(weight)
                declared = .proportional(max(.leastNonzeroMagnitude, weight * (1 - fraction)))
            }
            if case .proportional(let weight) = current {
                adjusted.append(weight)
                effective = .proportional(weight == 0 ? 0 : max(.leastNonzeroMagnitude, weight * (1 - fraction)))
            }
            nodes[id]?.slot.length = declared
            sizes[panel: key, along: axis.orientation] = effective == declared ? nil : .init(declared: declared, value: effective)
        }
        func share(_ weights: [Double]) -> GridLength {
            guard let largest = weights.max() else { return .fill }
            guard largest > 0 else { return .proportional(0) }
            let normalized = weights.reduce(0) { $0 + $1 / largest }
            return .proportional(max(.leastNonzeroMagnitude, normalized * fraction * largest))
        }
        let declared = share(original), effective = share(adjusted)
        nodes[inserted]?.slot.length = declared
        sizes[panel: .number(inserted), along: axis.orientation] = effective == declared ? nil : .init(declared: declared, value: effective)
        nodes[branch]?.sizes = sizes
    }

    mutating func transferSlot(from old: Int, to new: Int, under parent: DeskNode?) {
        guard let slot = nodes[old]?.slot else { return }
        nodes[new]?.slot = slot
        nodes[old]?.slot = DeskSlot()
        guard let parent, case .split(let axis, _) = parent.content else { return }
        var sizes = parent.sizes
        let key = SplitPanelKey.number(old)
        let adjustment = sizes[panel: key, along: axis.orientation]
        sizes[panel: key, along: axis.orientation] = nil
        sizes[panel: .number(new), along: axis.orientation] = adjustment
        nodes[parent.id]?.sizes = sizes
    }
}
