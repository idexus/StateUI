// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

struct SplitLayoutSize: Equatable {
    var length: GridLength = .fill
    var minimum: Double = 0
    var maximum: Double?
    var adjusted: GridLength?

    func validate(at path: String) {
        precondition(minimum.isFinite && minimum >= 0, "\(path): minimum must be finite and nonnegative.")
        if let maximum {
            precondition(maximum.isFinite && maximum >= minimum, "\(path): maximum must be finite and at least the minimum.")
        }
        switch length {
        case .automatic:
            break
        case .fixed(let extent):
            precondition(extent.isFinite && extent >= minimum && extent <= (maximum ?? .infinity),
                         "\(path): fixed length must be finite and within the slot's bounds.")
        case .proportional(let weight):
            precondition(weight.isFinite && weight > 0, "\(path): a proportional weight must be finite and positive.")
        }
    }
}
