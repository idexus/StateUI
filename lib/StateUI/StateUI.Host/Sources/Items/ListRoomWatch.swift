// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Whether a list with entries stands laid out with no room to show one - said once while it stands so, again only
/// after it had room - alike on every host and in the test model.
/// Design: docs/design/host/items.md#a-list-with-no-room
@_spi(Host) public struct ListRoomWatch: Sendable {
    /// Who gave the list the room it stands in.
    public enum Giver: Equatable, Sendable {
        /// A stack along the list's axis, which gives a child the room it asks for; a list asks for none.
        case stack
        /// A scroller, which gives its content room without end along its axis.
        case scroller
        /// Any other parent, or the window, named.
        case parent(String)
    }

    /// How a list stands once its toolkit laid it out.
    public struct Standing: Equatable, Sendable {
        /// How many entries the list holds.
        public var entries: Int
        /// Whether the user can meet the list: it and everything holding it shown, on the page shown.
        public var inSight: Bool
        /// The width the toolkit gave it.
        public var width: Double
        /// The height the toolkit gave it.
        public var height: Double
        /// Whether the author set the list's own width or height to nought: a list folded on purpose.
        public var foldedByAuthor: Bool
        /// Whether a split view's pane the list stands in stands with none of the room the list lacks: one the user
        /// dragged shut.
        public var foldedByUser: Bool
        /// The parent's name, the window's at the root.
        public var parent: String
        /// Who gave the list its room.
        public var giver: Giver

        /// A list's standing, as its toolkit laid it out.
        public init(entries: Int, inSight: Bool, width: Double, height: Double, foldedByAuthor: Bool,
                    foldedByUser: Bool, parent: String, giver: Giver) {
            self.entries = entries
            self.inSight = inSight
            self.width = width
            self.height = height
            self.foldedByAuthor = foldedByAuthor
            self.foldedByUser = foldedByUser
            self.parent = parent
            self.giver = giver
        }
    }

    private var said = false

    /// A watch that has said nothing.
    public init() {}

    /// The words to say for `standing`, where the list stands with no room now and nothing was said since it last
    /// had room; nil otherwise.
    public mutating func complaint(_ standing: Standing) -> String? {
        let noRoom = standing.entries > 0 && standing.inSight && !standing.foldedByAuthor && !standing.foldedByUser
            && (standing.width <= 0 || standing.height <= 0)
        guard noRoom else {
            said = false
            return nil
        }
        guard !said else { return nil }
        said = true
        return "ItemsView in \(standing.parent) stands \(Self.number(standing.width)) × "
            + "\(Self.number(standing.height)) with \(standing.entries) \(standing.entries == 1 ? "entry" : "entries"), "
            + "so it shows none: "
            + Self.reason(standing.giver)
            + ". Give the list a \(standing.width <= 0 && standing.height > 0 ? "width" : "height"), "
            + "or stand it in a Grid that fills its room."
    }

    private static func reason(_ giver: Giver) -> String {
        switch giver {
        case .stack: "a stack gives a child the room it asks for, and a list asks for none along its axis"
        case .scroller: "a scroller gives its content room without end, which a list does not fill"
        case .parent(let name): "its \(name) gave it no room"
        }
    }

    private static func number(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(value)
    }
}
