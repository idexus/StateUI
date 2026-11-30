// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

struct SplitPreset<Leaf: Equatable>: Equatable {
    enum Content: Equatable {
        case leaf(Leaf)
        case branch(Orientation, [SplitPreset])
    }

    var content: Content
    var size = SplitLayoutSize()
    var scope = false

    func sized(_ length: GridLength, minimum: Double, maximum: Double?) -> Self {
        var copy = self
        copy.size = SplitLayoutSize(length: length, minimum: minimum, maximum: maximum)
        return copy
    }

    func mapLeaves<New: Equatable>(at path: String, _ transform: (Leaf, String) -> New) -> SplitPreset<New> {
        size.validate(at: path)
        switch content {
        case .leaf(let value):
            return SplitPreset<New>(content: .leaf(transform(value, path)), size: size, scope: scope)
        case let .branch(axis, children):
            let mapped = children.enumerated().map { index, child in
                child.mapLeaves(at: "\(path)[\(index)]", transform)
            }
            return SplitPreset<New>(content: .branch(axis, mapped), size: size, scope: scope)
        }
    }
}
