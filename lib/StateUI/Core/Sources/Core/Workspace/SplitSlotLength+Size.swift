// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension SplitSlotLength {
    init(_ size: SplitLayoutSize) {
        let declared = size.length.archived
        self.init(kind: declared.kind, value: declared.value, minimum: size.minimum, maximum: size.maximum,
                  adjusted: size.adjusted.map { Adjusted(kind: $0.archived.kind, value: $0.archived.value) })
    }

    /// The slot's size, or nil for a length that is no length.
    var size: SplitLayoutSize? {
        guard let declared = GridLength(archived: kind, value), minimum.isFinite, minimum >= 0,
              maximum.map({ $0.isFinite && $0 >= minimum }) ?? true else { return nil }
        var size = SplitLayoutSize(length: declared, minimum: minimum, maximum: maximum)
        if let adjusted {
            guard let value = GridLength(archived: adjusted.kind, adjusted.value) else { return nil }
            size.adjusted = value
        }
        return size
    }
}

extension GridLength {
    var archived: (kind: String, value: Double) {
        switch self {
        case .automatic: ("automatic", 0)
        case .proportional(let share): ("proportional", share)
        case .fixed(let points): ("fixed", points)
        }
    }

    init?(archived kind: String, _ value: Double) {
        guard value.isFinite, value >= 0 else { return nil }
        switch kind {
        case "automatic": self = .automatic
        case "proportional" where value > 0: self = .proportional(value)
        case "fixed": self = .fixed(value)
        default: return nil
        }
    }
}

extension Orientation {
    var archived: String { self == .horizontal ? "horizontal" : "vertical" }

    init?(archived: String) {
        switch archived {
        case "horizontal": self = .horizontal
        case "vertical": self = .vertical
        default: return nil
        }
    }
}
