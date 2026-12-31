// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What a label is where it is no view of its own: a control's words and picture, a picker's option, a bar's words.
// Design: docs/design/views/builders.md#a-label-read-by-what-shows-it

extension Label {
    /// `control`, saying what the label says: its words with their font and color, its picture - none, said as none, so no
    /// style gives it one - and where the picture stands, each written or carried from its state as the control's own is. What
    /// is written on the whole label is left out, by name, said of `name`.
    func describing<Control: ElementView & TextualElement & FontElement & IconPlacementElement>(
        _ control: Control, called name: String
    ) -> Control where Control.Modified == Control {
        var said = control
        said.node.land(words.node)
        said.node.properties[IconElementContract.icon.token] = icon.memberValue
        switch iconSide {
        case nil: break
        case .value(let side)?: said = said.setValue(IconPlacementElementContract.iconSide, side)
        case .state(let side)?: said = said.twin(IconPlacementElementContract.iconSide, by: side)
        }
        switch iconSize {
        case nil: break
        case .value(let size)?:
            // A label with no picture has no square to say wrong.
            precondition(icon == nil || size > 0 && size.isFinite, "an icon's size is a finite number of points above nought")
            if size > 0, size.isFinite { said = said.setValue(IconPlacementElementContract.iconSize, size) }
        case .state(let size)?: said = said.twin(IconPlacementElementContract.iconSize, by: size)
        }
        switch iconSpacing {
        case nil: break
        case .value(let gap)?: said = said.setValue(IconPlacementElementContract.iconSpacing, gap)
        case .state(let gap)?: said = said.twin(IconPlacementElementContract.iconSpacing, by: gap)
        }
        let whole = writtenOnTheWhole
        if !whole.isEmpty { complain(Self.leftOutOfAControl(whole, of: name), code: .unsupportedContext) }
        return said
    }

    /// What is said of a label describing a control written with what the control takes itself: `names`, left out.
    static func leftOutOfAControl(_ names: [String], of control: String) -> String {
        "A \(control)'s label is its words, their look and its picture: \(names.joined(separator: ", ")) written on it "
            + "\(names.count == 1 ? "was" : "were") left out. Write \(names.count == 1 ? "it" : "them") on the \(control)"
    }

    /// The names of what is written on the label as a view - its room, its ground, a gesture, who it is - which is nobody's
    /// where the label is no view.
    var writtenOnTheWhole: [String] {
        guard written.isWritten else { return [] }
        // Read off the writing itself: landed on a view of another kind, a handle or an environment is gone already.
        let node = written.writing
        let left = node.projected(onto: Node(contract: MenuItemContract.self), by: ProjectionRules(carried: []))
        var names = Set(left.leftOut + left.refusing)
        for (name, isWritten) in [
            ("id", node.identity != nil),
            ("isVisible", node.setMembers.contains(VisualElementContract.isVisible.token)),
            ("onCreated", !node.created.isEmpty), ("onChanged", !node.watches.isEmpty), ("onDestroying", !node.destroying.isEmpty),
        ] where isWritten { names.insert(name) }
        return names.sorted()
    }

    /// Its words as a bar shows them: everything written on the label is written on its words, so each has the fate
    /// it has on a `Text` there - the bar's label's, left out by name, or refusing the item.
    /// Design: docs/design/views/builders.md#a-label-on-a-bar
    var barLabel: ToolbarLabel {
        var text = words
        text.node = written.landed(on: words.node)
        let label = ToolbarLabel(text, author: Label.nodeType, leaving: placed(sided: true))
        return icon.map(label.picture) ?? label
    }

    /// What it is as an option of a picker: its words, its picture and the side it stands on, which the picker shows its own
    /// way - whatever else is written on it left out, by name.
    /// Design: docs/design/views/controls.md#a-pickers-options
    var option: PickerOptionWritten {
        let look = words.node.projected(
            onto: Node(contract: MenuPickerContract.self),
            by: ProjectionRules(own: [TextElementContract.text.token], carried: []))
        return PickerOptionWritten(
            words, icon: icon, side: icon == nil ? nil : iconSide,
            leftOut: look.leftOut + look.refusing + writtenOnTheWhole + placed(sided: false))
    }

    /// The names of the square and the gap written for its picture, which only a page shows, and of its side where that is
    /// left out too (`sided`), a bar standing its items' pictures itself; none for a label with no picture, where they mean
    /// nothing.
    private func placed(sided: Bool) -> [String] {
        guard icon != nil else { return [] }
        let side = if case .value(.automatic)? = iconSide { false } else { sided && iconSide != nil }
        return (side ? ["iconSide"] : []) + (iconSize == nil ? [] : ["iconSize"]) + (iconSpacing == nil ? [] : ["iconSpacing"])
    }
}
