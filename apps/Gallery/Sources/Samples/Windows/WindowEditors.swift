import StateUI

// listing: WindowEditors
/// What the galleries' scene keeps for its windows' editors: the handle of each window's field, by its window.
@MainActor
final class WindowEditors {
    enum Failure: Error { case noEditor }

    private var fields: [ObjectIdentifier: Control<TextField>] = [:]

    /// A window's field arrived: its handle answers for that window from now on.
    func attach(_ field: Control<TextField>, to window: WindowSession) {
        fields[ObjectIdentifier(window)] = field
    }

    /// A window's field left. Only the handle that left goes with it: a cleanup that comes late takes nothing of
    /// the field standing there since.
    func detach(_ field: Control<TextField>, from window: WindowSession) {
        let key = ObjectIdentifier(window)
        if fields[key] === field { fields.removeValue(forKey: key) }
    }

    /// Focuses the field of `window`, and answers whether it took the focus.
    func focusEditor(in window: WindowSession) async throws -> Bool {
        guard let field = fields[ObjectIdentifier(window)] else { throw Failure.noEditor }
        return try await field.focus()
    }
}
// listing: end
