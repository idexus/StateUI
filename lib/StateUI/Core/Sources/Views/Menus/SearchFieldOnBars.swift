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

    /// What is said of a search field written on a page's foot.
    static let offTheFoot = "A page's search stands on its top bar: a SearchField written in .toolbar(.bottom) was left out. "
        + "Use .toolbar { SearchField($query) } on the page or put the field beside the bar."

    /// What is said of a search written in a toolbar standing in content: it is left out.
    static let offAToolbar = "A page's search stands on its top bar: a SearchField written in a Toolbar was left out. "
        + "Use .toolbar { SearchField($query) } on the page or put the field beside the bar."

    /// What a search field on a bar is: the bar's search, its text crossing as it does in content - the state's own
    /// attachment, both ways, which nobody reads as the bar is described - or its written words; its placeholder and
    /// being enabled from a state read as it is described, its submit heard; the rest left out by name.
    /// Design: docs/design/views/builders.md#a-search-field-on-a-bar
    @MainActor
    func barProjection() -> Projection {
        let text = TextElementContract.text.token
        var made = node.projected(onto: Node(contract: ToolbarSearchFieldContract.self), by: ProjectionRules(
            own: [text], carried: ProjectionRules.worn(by: ToolbarSearchFieldContract.self),
            readStates: [EnabledElementContract.isEnabled.token, PlaceholderElementContract.placeholder.token],
            carriedEvents: [SubmitElementContract.submitted.token]))
        if let tie = node.driven[text] {
            made.made.driven[text] = tie
        } else if let written = node.properties[text] {
            made.made.properties[text] = written
        }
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
