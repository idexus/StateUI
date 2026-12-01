// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

struct SplitLayoutSize: Equatable {
    var length: GridLength = .fill
    var minimum: Double = 0
    var maximum: Double?
    var adjusted: GridLength?

    /// Traps where the size is one no declaration can make, naming `path`.
    func validate(at path: String) {
        if let flaw { preconditionFailure("\(path): \(flaw)") }
    }

    /// What makes the size one no declaration can make, or nil: the bounds, the length within them, and an
    /// adjustment a divider can record for that length.
    var flaw: String? {
        guard minimum.isFinite && minimum >= 0 else { return "minimum must be finite and nonnegative." }
        if let maximum, !(maximum.isFinite && maximum >= minimum) {
            return "maximum must be finite and at least the minimum."
        }
        switch length {
        case .automatic:
            break
        case .fixed(let extent):
            guard extent.isFinite && extent >= minimum && extent <= (maximum ?? .infinity) else {
                return "fixed length must be finite and within the slot's bounds."
            }
        case .proportional(let weight):
            guard weight.isFinite && weight > 0 else { return "a proportional weight must be finite and positive." }
        }
        guard adjusted.map({ $0.adjusts(length) }) ?? true else { return "no divider records this adjustment." }
        return nil
    }
}
