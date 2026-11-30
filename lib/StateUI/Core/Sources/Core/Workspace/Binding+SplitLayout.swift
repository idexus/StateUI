// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Binding {
    @discardableResult
    func editSplitLayout<Item: SplitItem>(
        origin: WriteOrigin = .program,
        _ edit: (inout SplitLayout<Item>) throws -> Void
    ) rethrows -> Bool where Value == SplitLayout<Item> {
        guard reaches() else { return false }
        var draft = standing
        let revision = draft.revision
        try edit(&draft)
        guard draft.revision != revision else { return false }
        return put(draft, origin: origin)
    }
}
