// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension SearchField {
    /// What is said of a search field on a bar written with what the bar's search does not show: `names`, left out.
    static func leftOutOfABar(_ names: [String]) -> String {
        "A SearchField on a bar is the bar's search - its text, placeholder, being enabled and submitted: "
            + "\(names.joined(separator: ", ")) written on it \(names.count == 1 ? "was" : "were") left out"
    }

    /// What is said of a search field on a bar written with what the bar's search cannot honor: `names`, which keep
    /// it off.
    static func refusedOnABar(_ names: [String]) -> String {
        "A SearchField on a bar is the bar's search, what is typed heard through its state - SearchField($query): "
            + "written with \(names.joined(separator: ", ")), it stands on no bar"
    }

    /// When the search stands on its bar as its magnifier alone, which opens the field across the bar until it is
    /// closed holding no words: `.automatic`, the default, as the platform's bars do; `.always`, however wide the bar.
    ///
    ///     .toolbar {
    ///         SearchField($query).collapses(.always)
    ///         Button("Add") { add() }
    ///     }
    ///
    /// Off a bar a search field is a field: written there it is left out, which is said.
    public func collapses(_ value: SearchCollapse) -> Modified {
        let key = ToolbarSearchFieldContract.collapses.token
        return modified { field in
            // The bar's member, which a field in content wears not: put on it as it is, for its bar to take.
            field.properties[key] = value.memberValue
            // Run as a field in content is described; a bar takes the value and never runs it.
            field.readsWhenDescribed(writing: key) { field in
                field.properties[key] = nil
                complain(Self.collapsesOffABar, code: .unsupportedContext)
            }
        }
    }

    /// What is said of a search field in content told when to collapse.
    static let collapsesOffABar = "A SearchField collapses on a bar alone: .collapses written on one in content was left out"

    /// What a search field on a bar is: the bar's search, its text crossing as it does in content - the state's own
    /// attachment, both ways, which nobody reads as the bar is described - or its written words; its placeholder and
    /// being enabled from a state read as it is described, its submit and focus heard.
    /// Design: docs/design/views/builders.md#a-search-field-on-a-bar
    @MainActor
    func barProjection() -> Projection {
        let text = TextElementContract.text.token, collapses = ToolbarSearchFieldContract.collapses.token
        var made = node.projected(onto: Node(contract: ToolbarSearchFieldContract.self), by: ProjectionRules(
            own: [text, collapses], carried: ProjectionRules.worn(by: ToolbarSearchFieldContract.self),
            readStates: [EnabledElementContract.isEnabled.token, PlaceholderElementContract.placeholder.token],
            carriedEvents: [SubmitElementContract.submitted.token, FocusElementContract.isFocusedChanged.token],
            carriesControl: true))
        if let tie = node.driven[text] {
            made.made.driven[text] = tie
        } else if let written = node.properties[text] {
            made.made.properties[text] = written
        }
        made.made.properties[collapses] = node.properties[collapses]
        made.refusing = Array(Set(made.refusing)).sorted()
        made.leftOut = Array(Set(made.leftOut)).sorted()
        if !made.refusing.isEmpty {
            complain(Self.refusedOnABar(made.refusing))
        } else if !made.leftOut.isEmpty {
            complain(Self.leftOutOfABar(made.leftOut))
        }
        return made
    }
}
