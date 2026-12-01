// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension SplitSize {
    init(_ size: SplitLayoutSize) {
        let declared = size.length.archived
        self.init(kind: declared.kind, value: declared.value, minimum: size.minimum, maximum: size.maximum,
                  adjusted: size.adjusted.map { Adjusted(kind: $0.archived.kind, value: $0.archived.value) })
    }

}

extension SplitLayoutSize {
    /// The size `archived` keeps, or nil for one no declaration and divider can make.
    init?(archived: SplitSize) {
        guard let declared = GridLength(archived: archived.kind, archived.value) else { return nil }
        self.init(length: declared, minimum: archived.minimum, maximum: archived.maximum)
        if let adjusted = archived.adjusted {
            guard let value = GridLength(archived: adjusted.kind, adjusted.value) else { return nil }
            self.adjusted = value
        }
        guard flaw == nil else { return nil }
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

    /// The length `kind` and `value` name, or nil; whether it may stand where it is, its size's `flaw` says.
    init?(archived kind: String, _ value: Double) {
        guard value.isFinite, value >= 0 else { return nil }
        switch kind {
        case "automatic": self = .automatic
        case "proportional": self = .proportional(value)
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
