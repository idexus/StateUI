// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Takes the one view that says how a picker's value shows: a `Label`, its words with their picture, or a `Text`, its words
/// alone.
///
///     Picker(Place.allCases, selection: $place) { place in
///         switch place {
///         case .home: Label("Home", icon: .home)
///         case .search: Label("Search", icon: .search)
///         case .anywhere: Text("Anywhere")
///         }
///     }
///
/// A `switch` and an `if/else` work in one; every value says one view, so an `if` alone and two views do not compile, and
/// neither does another control.
@resultBuilder @MainActor
public enum PickerLabelBuilder {
    /// Words with a picture.
    public static func buildExpression(_ expression: Label) -> Label {
        expression
    }

    /// Words alone.
    public static func buildExpression(_ expression: Text) -> Label {
        Label(wordsAlone: expression)
    }

    /// The one view the closure says.
    public static func buildBlock(_ component: Label) -> Label {
        component
    }

    /// The `if` branch of an if/else.
    public static func buildEither(first component: Label) -> Label {
        component
    }

    /// The `else` branch.
    public static func buildEither(second component: Label) -> Label {
        component
    }
}

/// One value of a picker as its label says it: its words as they stand now, whether a state says them, its picture, and
/// what is written on the label that no option shows, by name.
/// Design: docs/design/views/controls.md#a-pickers-options
struct PickerOptionWritten {
    let words: @MainActor () -> String
    let isFromState: Bool
    let icon: ImageSource?
    let leftOut: [String]

    /// The option `text` says, `written` - all that is written on the view it is - left out but for its words.
    @MainActor
    init(_ text: Text, written: Node, icon: ImageSource?, leaving own: [String]) {
        let key = TextElementContract.text.token
        if let state = text.node.driven[key], let current = state.current {
            words = { current().memberValue(as: state.laneKind)?.string ?? "" }
            isFromState = true
        } else {
            let said = text.node.properties[key]?.string
            if said == nil { complain(Self.wordless, code: .unsupportedContext) }
            words = { said ?? "" }
            isFromState = false
        }
        let left = written.projected(
            onto: Node(contract: MenuPickerContract.self), by: ProjectionRules(own: [key], carried: []))
        self.icon = icon
        leftOut = left.leftOut + left.refusing + own
    }

    /// What is said, once, of an option with no words of its own.
    static let wordless = "A Picker's option with no words of its own - none, or spans - has no name to show or to be read by"
}
