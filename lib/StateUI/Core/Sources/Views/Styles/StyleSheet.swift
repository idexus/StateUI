// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The styles an application makes available.
///
/// Written into the application's session, so they apply to the whole
/// application:
///
///     application.styles = StyleSheet {
///         Style<Text>().textColor(AppColors.text)
///         Style<Button>(.danger).background(.firebrick)
///     }
///
/// Writing a new sheet restyles every control.
public struct StyleSheet {
    /// Every style, in writing order, each with what it is based on already
    /// under it - the one storage the two maps below point into.
    var written: [AnyStyle] = []

    /// Where the one every control of a type gets is.
    private var implicit: [NodeType: Int] = [:]

    /// Where the ones asked for by name are.
    private var keyed: [Filed: Int] = [:]

    /// Where the ones a value of a control's member gets are - a button's role's, a picker's presentation's.
    private var variants: [(variant: StyleVariant, at: Int)] = []

    /// A keyed style's place: its control's type and its key's name, as a key is typed by its control.
    private struct Filed: Hashable {
        let target: NodeType
        let name: String
    }

    /// The styles the closure describes, with every `basedOn` chain flattened.
    ///
    /// Two styles under one key, or two implicit ones for one target, are one:
    /// the LAST wins, as a second assignment to one dictionary key does.
    public init(@StyleBuilder styles: () -> [AnyStyle]) {
        written = styles()

        for (index, style) in written.enumerated() {
            if let key = style.key {
                keyed[Filed(target: style.target, name: key)] = index
            } else if style.target == ToolbarGroupContract.nodeType, style.variant == nil {
                complain(BarRole.groupWithNoRole)
            } else if style.target == BarRole.label.target, style.variant == nil {
                complain("A Label is composed in page content. Use Style<Label>(.toolbarLabel) for labels on a bar.")
            } else if let variant = style.variant {
                if let filed = variants.firstIndex(where: { $0.variant == variant }) {
                    variants[filed].at = index
                } else {
                    variants.append((variant, index))
                }
            } else {
                implicit[style.target] = index
            }
        }

        // Against what was written, so a style may start from one below it.
        let unflattened = written

        for index in written.indices {
            written[index] = StyleSheet.flatten(written[index], from: unflattened, keyed: keyed)
        }

        // A variant's style stands over the implicit one, wherever either was written.
        // Design: docs/design/views/styles.md#a-style-for-a-variant
        for index in variants.map(\.at) {
            guard let base = implicit[written[index].target].map({ written[$0] }) else { continue }
            written[index].properties = base.properties.merging(written[index].properties) { _, mine in mine }
            written[index].states = merged(base.states, with: written[index].states)
        }

        // A bar's role at one edge stands over the role's own look, wherever either was written.
        for role in BarRole.all {
            guard let base = keyed[Filed(target: role.target, name: role.name)] else { continue }
            for edge in [ToolbarEdge.top, .bottom] {
                guard let at = keyed[Filed(target: role.target, name: role.name(at: edge))] else { continue }
                written[at] = Self.layered(written[at], over: written[base]) ?? written[at]
            }
        }
    }

    /// One style with everything it is based on already under it; `chain`
    /// stops a cycle where it began.
    private static func flatten(
        _ style: AnyStyle,
        from written: [AnyStyle],
        keyed: [Filed: Int],
        chain: Set<String> = []
    ) -> AnyStyle {
        guard let key = style.basedOn, !chain.contains(key), let at = keyed[Filed(target: style.target, name: key)] else {
            return style
        }

        let base = StyleSheet.flatten(
            written[at], from: written, keyed: keyed, chain: chain.union([key]))

        var result = style
        result.properties = base.properties.merging(style.properties) { _, mine in mine }
        result.states = merged(base.states, with: style.states)

        return result
    }

    /// The style a node wears: none where it asks for the platform's own look,
    /// the keyed one it asks for
    /// where that is for its type, the one for a value it holds - a button's role, a picker's
    /// presentation - or else the one every control of its type gets.
    @MainActor
    func style(for node: Node) -> AnyStyle? {
        let key = node.properties[StyledElementContract.style.token]?.name
        if key == platformStyle.name { return nil }
        if let standing = node.barStanding, let role = BarRole.of(node.type, author: standing.author) {
            return barStyle(asked: key, standing, role)
        }
        // A button in a link's form wears a link's styles, and a key is found among its own type's styles alone.
        // Design: docs/design/views/styles.md#a-links-look
        let target = node.styleTarget
        if let key, let at = keyed[Filed(target: target, name: key)] {
            return written[at]
        }
        if let at = variants.first(where: { $0.variant.worn(by: node) })?.at {
            return written[at]
        }

        return implicit[target].map { written[$0] }
    }

    /// A bar's element's look: the style its own key names for the kind of view its author wrote, else its role's at
    /// its bar's edge - never a page's look for that kind - as much of it as the element wears.
    /// Design: docs/design/views/styles.md#a-bars-look
    private func barStyle(asked key: String?, _ standing: BarStanding, _ role: BarRole) -> AnyStyle? {
        let own = key.flatMap { key in
            key == role.name ? nil : keyed[Filed(target: standing.author, name: key)]
        }
        let at = own ?? keyed[Filed(target: role.target, name: role.name(at: standing.edge))]
            ?? keyed[Filed(target: role.target, name: role.name)]
        return at.map { role.dressing(written[$0]) }
    }

    /// `top` standing over `base`: what `top` writes wins, the rest is `base`'s; either alone where the other is none.
    private static func layered(_ top: AnyStyle?, over base: AnyStyle?) -> AnyStyle? {
        guard var top else { return base }
        guard let base else { return top }
        top.properties = base.properties.merging(top.properties) { _, mine in mine }
        top.states = merged(base.states, with: top.states)
        return top
    }

    /// Whether two sheets say the same thing - read once per render, to decide
    /// whether a composed view may still be carried.
    static func same(_ one: StyleSheet?, _ other: StyleSheet?) -> Bool {
        switch (one, other) {
        case (nil, nil): return true
        case (let one?, let other?): return same(one.written, other.written)
        default: return false
        }
    }

    private static func same(_ one: [AnyStyle], _ other: [AnyStyle]) -> Bool {
        one.count == other.count && zip(one, other).allSatisfy { mine, theirs in
            mine.target == theirs.target
                && mine.key == theirs.key
                && mine.variant == theirs.variant
                && mine.properties == theirs.properties
                && mine.states == theirs.states
        }
    }
}

/// The node as the host will see it: its style's values under its own, and
/// the states of both - the one place a style is applied.
/// Design: docs/design/views/styles.md#applying-a-style
@MainActor
func styled(_ node: Node, with sheet: StyleSheet?) -> Node {
    let style = sheet?.style(for: node)

    // Asked first: assigning nil to a missing key still copies the storage.
    guard style != nil || node.properties[StyledElementContract.style.token] != nil else { return node }

    var node = node
    node.properties[StyledElementContract.style.token] = nil

    guard let style = style else { return node }

    // The control's own values win, one property at a time.
    if !style.properties.isEmpty {
        node.properties = style.properties.merging(node.properties) { _, own in own }
    }

    if !style.states.isEmpty {
        node.controlStates = merged(style.states, with: node.controlStates)
    }

    return node
}
