// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Picker {
    /// What is said of a picker on a bar with nothing selected and neither a placeholder nor a name.
    static let namelessOnABar = "A Picker on a bar says its selected value's words - with nothing selected its "
        + "placeholder, else its name for assistive technology: with neither it says nothing"

    /// What is said of a picker on a bar written with what a bar's button does not show: `names`, left out.
    static func leftOutOfABar(_ names: [String]) -> String {
        "A Picker on a bar is a button saying its selected value, its options in its menu: "
            + "\(names.joined(separator: ", ")) written on it \(names.count == 1 ? "was" : "were") left out"
    }

    /// What is said of a picker on a bar written with what no bar honors: `names`, which keep it off.
    static func refusedOnABar(_ names: [String]) -> String {
        "A Picker on a bar opens its options in its button's menu: written with \(names.joined(separator: ", ")), it "
            + "stands on no bar"
    }

    /// What a picker on a bar is: a bar's button saying the selected value's words - its placeholder, else its name,
    /// while nothing is selected - with its picture where it has one, read as it is described, whose click opens the picker's options as one group, the
    /// selected one checked; its form and what a bar's button does not wear are left out by name.
    /// Design: docs/design/views/builders.md#a-picker-in-a-menu
    @MainActor
    func barProjection() -> Projection {
        let options = ChoiceElementContract.options.token
        let group = menuGroup(saying: false)
        // The choice is its group's to hear; the button takes what is left.
        var button = node
        button.events[ChoiceElementContract.selectedIndexChanged.token] = nil
        var made = button.projected(onto: Node(contract: ToolbarButtonContract.self), by: ProjectionRules(
            own: [options, .icons, ChoiceElementContract.selectedIndex.token,
                  PlaceholderElementContract.placeholder.token],
            carried: ProjectionRules.worn(by: ToolbarButtonContract.self),
            readStates: [EnabledElementContract.isEnabled.token],
            carriedEvents: [], carriesStyle: true))
        made.made.barStanding = BarStanding(author: PickerContract.nodeType)
        made.refusing = Array(Set(made.refusing + group.refusing)).sorted()
        made.leftOut = Array(Set(made.leftOut)).sorted()
        if !made.refusing.isEmpty {
            complain(Self.refusedOnABar(made.refusing))
            return made
        }
        if !made.leftOut.isEmpty { complain(Self.leftOutOfABar(made.leftOut)) }

        made.made.write(ButtonMenuElementContract.menuOpening, .click)
        // The button is who the picker is, and lives its life; its group in the menu is the button's own part.
        var part = group.made
        part.identity = nil
        (part.created, part.destroying, part.watches) = ([], [], [])
        made.made.children = [Node(contract: ButtonMenuContract.self, children: [part])]
        let (captions, icons) = (captions, icons)
        // Written, or said by a state, which is read as the button is described.
        let said = { @MainActor [node] (property: PropertyKey) -> String? in
            guard let state = node.driven[property]?.current else { return node.properties[property]?.string }
            return String(carried: state())
        }
        let place = selectedPlace
        made.made.readsWhenDescribed(writing: TextElementContract.text.token) { button in
            let (at, captions) = (place(), captions())
            let words = captions.indices.contains(at) ? captions[at]
                : said(PlaceholderElementContract.placeholder.token) ?? said(VisualElementContract.accessibilityLabel.token) ?? ""
            if words.isEmpty { complain(Self.namelessOnABar) }
            button.properties[TextElementContract.text.token] = .string(words)
        }
        // Described by labels, it says a value's picture or that it has none, so no style of a bar's buttons gives it one.
        if saysPictures {
            made.made.readsWhenDescribed(writing: IconElementContract.icon.token) { button in
                let at = place()
                let picture: ImageSource? = icons.indices.contains(at) ? icons[at] : nil
                button.properties[IconElementContract.icon.token] = picture.memberValue
            }
        }
        return made
    }
}

extension Picker: ToolbarItem, BarWritten {
    var barItem: BarItem { BarItem(barProjection()) }
}
