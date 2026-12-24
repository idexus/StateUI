// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The control dictionary - docs/controls - as the library's contracts and the
// hosts' test runs say it is. A page per element contract and per tier,
// rendered whole: the contract's doc, its example (ControlDictionary+Examples.swift),
// what it wears, and a row per member with
// its kind, its value, its layer and a mark for every host. The index and the
// platform contract are written by hand around the tables rendered here, which
// stand between `<!-- name:begin -->` and `<!-- name:end -->`.
//
// A host's column is its runs' verdicts alone: each host's suite runs the
// conformance families and writes what each said to
// `lib/StateUI/exports/marks/<host>/<Family>.txt` - ✅, ☑️ and what is missing, – and why,
// or why a cell stays empty - read here. Nothing a host declares by hand marks
// a cell.
//
// The rest is read as text: the doc comments over the contracts and over
// `ElementLayer`'s cases; the platform contract's "Native control mapping",
// the one hand-written input; and, from the sources declaring them, the `on…`
// modifiers events are heard through.

import Foundation
@_spi(Host) @testable import StateUI

/// What an event carries, read off its declaration.
fileprivate protocol EventShape {
    var payloadType: Any.Type { get }
}

extension ElementEvent: EventShape {
    fileprivate var payloadType: Any.Type { Payload.self }
}

/// What an act takes and what it answers, read off its declaration.
fileprivate protocol ActShape {
    var argumentsType: Any.Type { get }
    var answerType: Any.Type { get }
}

extension ElementAct: ActShape {
    fileprivate var argumentsType: Any.Type { Arguments.self }
    fileprivate var answerType: Any.Type { Answer.self }
}

/// docs/controls as the contracts and the hosts' runs say it is.
struct ControlDictionary {
    /// Every host the matrix has a column for, in the columns' order.
    static let platforms = ["AppKit", "UIKit", "Android Views", "WinUI 3", "GTK 4", "Web"]

    /// What each mark means, in the legend's order.
    static let legend: [(mark: String, meaning: String)] = [
        ("✅", "Proven by every test of it that ran on that host."),
        ("☑️", "Proven, the host recording what is missing."),
        ("✓", "Proven only through the host's own entry or record, not the toolkit's; it counts as met."),
        ("–", "Never on that host's family, which meets the contract there."),
        ("🧩", "Left to the application, which registers its own control for it with that host."),
        ("❌", "A test of it failed."),
        ("◐", "Some of its tests proved it, another could not run or read."),
        ("·", "The driver cannot yet do or read what its test needs."),
        ("⏸", "Its test waits on a member the host does not realize."),
        ("⌛", "Said at another revision of its family than it stands at."),
        ("empty", "Not realized, or no run - the note says which."),
    ]

    /// The legend as a table: each mark and what it means.
    static var legendTable: String {
        (["| Mark | Meaning |", "| :---: | --- |"] + legend.map { "| \($0.mark) | \($0.meaning) |" })
            .joined(separator: "\n")
    }

    /// The line over every page: that it is rendered, and how it is rendered again.
    static let rendered = "<!-- Run stateui repo docs update to render this page from the contracts "
        + "and the host verdicts in lib/StateUI/exports/marks. -->"

    /// The elements the library makes itself, which no view an application writes becomes - a split's divider: its
    /// events are the library's, named by their member alone, never by a modifier no application can write there.
    static let madeByTheLibrary: Set<String> = ["SplitDivider"]

    /// The sources outside Views/ that declare an element's `on…` modifiers.
    static let modifierSources: Set<String> = [
        "SceneElement.swift", "ApplicationSession.swift", "SceneSession.swift", "WindowSession.swift",
    ]

    /// A document the dictionary needs and cannot read as it expects.
    struct Unreadable: Error, CustomStringConvertible {
        let description: String
    }

    /// One host's column: what its runs of the conformance families said, subject by subject, and which of it
    /// was said at another revision of its family than it stands at.
    struct Column {
        /// The host, as its column is headed.
        let host: String

        /// Each verdict its runs wrote, by what it is about: "Button.clicked", "Button".
        let verdicts: [String: HostVerdict]

        /// The subjects a verdict of which was said at another revision of its family - or at none.
        let stale: Set<String>

        /// The mark and the note `member` of `element` has on this host - or `element` itself, where `member` is
        /// nil: what its runs said, or ⌛ with no note where it was said at another revision.
        /// Design: docs/design/contracts/dictionary.md#marks
        func mark(of member: String?, on element: String) -> (mark: String, note: String) {
            let subject = member.map { "\(element).\($0)" } ?? element
            let (mark, note) = Self.shown(verdicts[subject]?.mark)
            guard stale.contains(subject), verdicts[subject] != nil else { return (mark, note) }
            return ("⌛", "")
        }

        /// How a verdict is shown: its mark, and the note that says more.
        private static func shown(_ mark: HostVerdict.Mark?) -> (mark: String, note: String) {
            switch mark {
            case .proven?: ("✅", "")
            case .partial(let missing)?: ("☑️", missing)
            case .notPlanned(let reason)?: ("–", reason)
            case .failed(let message)?: ("❌", message)
            case .partly(let why)?: ("◐", why)
            case .byHost(let why)?: ("✓", "only through the host's own: \(why)")
            case .byApplication?: ("🧩", "the application registers its own control")
            case .cannot(let why)?: ("·", "cannot \(why)")
            case .inapplicable(let why)?: ("·", "cannot \(why)")
            case .waiting(let gap)?: ("⏸", "waits on \(gap), not realized yet")
            case .notRealized?: ("", "not realized")
            case nil: ("", "")
            }
        }
    }

    /// What one element's page says, and what its marks add up to.
    struct Page {
        /// The page.
        let text: String

        /// How many members it lists, its own and its tiers'.
        let members: Int

        /// Each host's count of members realized in full, in part, and not planned.
        let marks: [String: Marks]
    }

    /// One host's count of an element's members, by mark.
    struct Marks {
        var done = 0
        var partial = 0
        var notPlanned = 0
        var byApplication = 0
        var byHost = 0
        var failed = 0

        /// The members the host meets the contract on: realized in full, proven only through the host's own, or not
        /// planned for its family.
        var met: Int { done + notPlanned + byHost }

        /// Whether the host has any mark that is counted or shown in a total.
        var any: Bool { met + partial + byApplication + failed > 0 }
    }

    /// Every element contract, by name.
    let elements: [any ElementContract.Type]

    /// Every tier, in the dictionary's order.
    let tiers: [any Tier.Type]

    /// The hosts' columns, each what its runs said.
    let columns: [Column]


    /// The `on…` spellings each event is heard through.
    let spellings: [String: Set<String>]

    /// The events an element takes in its initializer, by the element and the event: the initializer's label.
    let initializerEvents: [String: [String: String]]

    /// Each surface's native counterpart on each host.
    let mapping: [String: [String: String]]

    /// Each layer, and what it means.
    let layers: [(name: String, meaning: String)]

    /// Each contract's doc, by the contract.
    private let documentation: [ObjectIdentifier: String]

    /// Where each contract is declared, under lib/StateUI/Core/Sources, by the contract.
    private let declared: [ObjectIdentifier: String]

    /// The dictionary as everything it is rendered from stands now, or with `columns` for the hosts' verdicts.
    init(columns: [Column]? = nil) throws {
        elements = LibraryContracts.elements.sorted { $0.name < $1.name }
        tiers = LibraryContracts.tiers
        self.columns = try columns ?? Self.columns()
        spellings = try Self.handlerSpellings()
        initializerEvents = try Self.initializerEvents()
        mapping = try Self.nativeMapping()
        layers = try Self.layers()

        var documentation: [ObjectIdentifier: String] = [:]
        var declared: [ObjectIdentifier: String] = [:]
        for contract in LibraryContracts.all {
            documentation[ObjectIdentifier(contract)] = try Self.documentation(of: contract)
            declared[ObjectIdentifier(contract)] = try Self.path(of: contract)
        }
        self.documentation = documentation
        self.declared = declared
    }

    // MARK: - The pages

    /// Every page, by its path under docs/controls.
    func pages() -> [String: String] {
        var pages: [String: String] = [:]

        for element in elements {
            pages["\(element.name).md"] = page(of: element).text
        }

        for tier in tiers {
            pages["tiers/\(tier.name).md"] = page(ofTier: tier)
        }

        pages.merge((try? Self.compositionPages()) ?? [:]) { element, _ in element }
        return pages
    }

    /// One element's page: its doc, what it wears, its own members, then each
    /// tier's, every member with a mark for each host.
    func page(of element: any ElementContract.Type) -> Page {
        let name = element.name
        let worn = tiers.filter { tier in element.worn.contains { ObjectIdentifier($0) == ObjectIdentifier(tier) } }
        var members = 0
        var marks: [String: Marks] = [:]

        // A table of HTML, as a Markdown table spans no cell: a member's notes stand in a row beneath it, across
        // every cell but its name, which spans both rows (`group`).
        func table(of contract: any Contract.Type, tier: String?) -> [String] {
            var lines = ["<table>", Self.head(["Member", "Kind", "Value", "Layer"] + Self.platforms)]

            for member in contract.members {
                var described = describe(member)
                if let label = initializerEvents[name]?[member.name] { described[0] = "`\(label):` (`\(member.name)`)" }
                if Self.madeByTheLibrary.contains(name) { described[0] = "`\(member.name)`" }
                var cells = described.map { "<td>\(Self.html($0))</td>" }
                var notes: [String: String] = [:]

                for platform in Self.platforms {
                    guard let column = column(of: platform) else {
                        cells.append("<td></td>")
                        continue
                    }

                    let (mark, note) = column.mark(of: member.name, on: name)
                    cells.append(#"<td align="center">"# + mark + "</td>")
                    notes[platform] = note

                    if mark == "✅" { marks[platform, default: Marks()].done += 1 }
                    if mark == "☑️" { marks[platform, default: Marks()].partial += 1 }
                    if mark == "–" { marks[platform, default: Marks()].notPlanned += 1 }
                    if mark == "🧩" { marks[platform, default: Marks()].byApplication += 1 }
                    if mark == "✓" { marks[platform, default: Marks()].byHost += 1 }
                    if mark == "❌" { marks[platform, default: Marks()].failed += 1 }
                }

                let noted = Self.notes(notes)
                lines += Self.group(cells, notes: noted.map(Self.html).joined(separator: "<br>"))
                members += 1
            }

            return lines + ["</table>"]
        }

        var tables = ["## \(name)'s own members", ""]
        tables += element.members.isEmpty
            ? ["\(name) declares no members of its own."]
            : (Self.madeByTheLibrary.contains(name) ? [] : ((try? writtenTable(of: element)) ?? []) + ["", "How far each platform takes them:", ""])
                + table(of: element, tier: nil)
        tables.append("")
        for tier in worn {
            tables += ["## From [\(tier.name)](tiers/\(tier.name).md)", "", Self.firstSentence(doc(of: tier)), ""]
            tables += table(of: tier, tier: tier.name) + [""]
        }

        let body = [
            Self.rendered, "",
            "# \(name)", "",
            doc(of: element), "",
        ] + Self.exampleBlock(of: element) + Self.registrationBlock(of: element) + Self.guideBlock(of: element) + [
            "Layer: `\(element.layer)`. " + meaning(of: element.layer), "",
            worn.isEmpty
                ? "Inherits nothing: every member below is its own."
                : "Inherits: " + worn.map { "[\($0.name)](tiers/\($0.name).md)" }.joined(separator: " · "),
            "",
            Self.legendTable, "",
            "See [the dictionary](README.md) for how a mark is given.", "",
        ] + hosts(of: name, members: members, marks: marks) + [
            "",
            "Declared in `lib/StateUI/Core/Sources/\(declared[ObjectIdentifier(element)] ?? "")`.", "",
        ] + tables

        return Page(text: Self.ending(body), members: members, marks: marks)
    }

    /// Where an element stands on each host: whether its test proved the host makes it, how many of its `members`
    /// the host meets by mark, what it is there, and why a mark is empty.
    func hosts(of element: String, members: Int, marks: [String: Marks]) -> [String] {
        var lines = ["<table>", Self.head(["Host", "Created", "Members (\(members))", "Realization"])]

        for platform in Self.platforms {
            let counted = Self.counted(marks[platform] ?? Marks())
            let created: (mark: String, note: String)
            if let column = column(of: platform) {
                let own = column.mark(of: nil, on: element)
                created = own.mark.isEmpty && own.note.isEmpty
                    ? ("", column.verdicts[element] == nil ? "no run of it on these sources" : "not realized")
                    : own
            } else {
                created = ("", "no host yet")
            }

            lines += Self.group([
                "<td>\(platform)</td>", #"<td align="center">"# + created.mark + "</td>",
                "<td>\(Self.html(counted))</td>", "<td>\(Self.html(realization(of: element, on: platform)))</td>",
            ], notes: Self.html(created.note))
        }

        return lines + ["</table>"]
    }

    /// One tier's page: its doc, what it wears, who wears it, and its members.
    func page(ofTier tier: any Contract.Type) -> String {
        let wearers = elements.filter { element in
            element.worn.contains { ObjectIdentifier($0) == ObjectIdentifier(tier) }
        }
        var body = [Self.rendered, "", "# \(tier.name)", "", doc(of: tier), ""] + Self.exampleBlock(of: tier) + Self.guideBlock(of: tier)

        if !tier.tiers.isEmpty {
            body += ["Wears: " + tier.tiers.map { "[\($0.name)](\($0.name).md)" }.joined(separator: " · "), ""]
        }

        body += [
            "Worn by: " + wearers.map { "[\($0.name)](../\($0.name).md)" }.joined(separator: " · "), "",
            "Declared in `lib/StateUI/Core/Sources/\(declared[ObjectIdentifier(tier)] ?? "")`.", "",
            "How each of them realizes these members is on its own page.", "",
        ]
        body += (try? writtenTable(of: tier, home: "../")) ?? []

        return Self.ending(body)
    }

    /// A member's first four cells: its name - with the `on…` modifier an event
    /// is heard through - its kind, its value and its layer.
    func describe(_ member: any ContractMember) -> [String] {
        let facts = (member as? any DeclaredMember)?.facts
        var name = "`\(member.name)`"

        if facts?.kind == .event, let heard = spellings[member.name], heard.count == 1, let spelling = heard.first {
            name = "`\(spelling)` (`\(member.name)`)"
        }

        let value = Self.value(of: member)

        return [
            name,
            facts.map { "\($0.kind)" } ?? "",
            value.isEmpty ? "" : "`\(value)`",
            facts?.layer.map { "\($0)" } ?? "",
        ]
    }

    /// What an element is on one host, from the platform contract's mapping.
    func realization(of element: String, on platform: String) -> String {
        switch mapping[element]?[platform] {
        case "—"?: "no honest native counterpart"
        case let native? where !native.isEmpty: native
        default: "no native counterpart is named yet"
        }
    }

    /// A contract's example as a Swift block and the empty line after it; nothing where it has none.
    static func exampleBlock(of contract: any Contract.Type) -> [String] {
        example(of: contract).map { ["```swift", $0, "```", ""] } ?? []
    }

    /// What an application registers where a host does not realize the element, under its example: the words,
    /// pointing to the hosts' pages.
    static func registrationBlock(of contract: any Contract.Type) -> [String] {
        registrations.first { ObjectIdentifier($0.contract) == ObjectIdentifier(contract) }
            .map { [$0.words, ""] } ?? []
    }

    /// A contract's doc.
    func doc(of contract: any Contract.Type) -> String {
        documentation[ObjectIdentifier(contract)] ?? ""
    }

    /// What a layer means.
    func meaning(of layer: ElementLayer) -> String {
        layers.first { $0.name == "\(layer)" }?.meaning ?? ""
    }

    // MARK: - The tables

    /// The elements the index lists as controls - those that wear View - and
    /// the rest, the parts of an application's structure.
    var split: (controls: [any ElementContract.Type], structure: [any ElementContract.Type]) {
        let view = ObjectIdentifier(ViewContract.self)
        let wearsView = { (element: any ElementContract.Type) in element.worn.contains { ObjectIdentifier($0) == view } }

        return (elements.filter(wearsView), elements.filter { !wearsView($0) })
    }

    /// The index's tables, by the block each stands in.
    func indexBlocks() -> [String: String] {
        [
            "controls": summary(of: split.controls, heading: "Control", linking: ""),
            "structure": summary(of: split.structure, heading: "Part", linking: ""),
            "tiers": tiers.map { "- [\($0.name)](tiers/\($0.name).md) - " + Self.firstSentence(doc(of: $0)) }
                .joined(separator: "\n"),
            "layers": layers.map { "- `\($0.name)` - \($0.meaning)" }.joined(separator: "\n"),
            "legend": Self.legendTable,
        ]
    }

    /// The platform contract's rendered tables, by the block each stands in.
    func contractBlocks() -> [String: String] {
        [
            // Two tables in one block, so each is titled where it is
            // rendered: the index puts its own under headings of its own, and
            // a reader meeting the second table here has nothing else to tell
            // them it counts the parts rather than the controls.
            "dictionary": "### Controls\n\n"
                + summary(of: split.controls, heading: "Control", linking: "controls/")
                + "\n\n### Application structure\n\n"
                + summary(of: split.structure, heading: "Part", linking: "controls/"),
            "creation": creationTable(),
            "members": memberTable(),
            "shared": sharedTable(),
            "acts": actTable(),
        ]
    }

    /// Every name the contracts declare, by the block it stands in on the page for whoever changes one.
    func vocabularyBlocks() -> [String: String] { ["vocabulary": vocabulary()] }

    /// A row per element, linked to its page: the layer that realizes it, and
    /// a ✅ for each host whose test proved it makes it.
    func creationTable() -> String {
        var lines = [Self.header("Element", "Layer"), Self.rule(leading: 2)]

        for element in elements {
            let marks = Self.platforms.map { column(of: $0)?.mark(of: nil, on: element.name).mark ?? "" }

            lines.append(Self.row(["[\(element.name)](controls/\(element.name).md)", "\(element.layer)"] + marks))
        }

        return lines.joined(separator: "\n")
    }

    /// A row per contract with properties or events, naming them: the tiers
    /// with no mark - each element wearing one realizes its members apart,
    /// marked on its own page - then the elements, each host's cell counting
    /// theirs by mark. Their acts are the act table's.
    func memberTable() -> String {
        var tierLines = [Self.row(["Tier", "Members", "Count"]), Self.row(["---", "---", "---"])]
        var elementLines = [Self.header("Element", "Members", "Count"), Self.rule(leading: 3)]

        for contract in contracts {
            let described = Self.described(by: contract)

            guard !described.isEmpty else { continue }

            let cells = [
                "[\(contract.name)](\(Self.page(of: contract)))",
                described.map { describe($0)[0] }.joined(separator: ", "), "\(described.count)",
            ]

            guard let element = contract as? any ElementContract.Type else {
                tierLines.append(Self.row(cells))
                continue
            }

            elementLines.append(Self.row(cells + Self.platforms.map { platform in
                Self.tallied(described.map { column(of: platform)?.mark(of: $0.name, on: element.name).mark ?? "" })
            }))
        }

        return "### Tiers\n\n" + tierLines.joined(separator: "\n")
            + "\n\n### Elements\n\n" + elementLines.joined(separator: "\n")
    }

    /// A row per property and event of the three tiers every view wears, with
    /// no mark: each view realizes them apart, marked on its own page.
    func sharedTable() -> String {
        var lines = [Self.row(["Member", "Tier", "Kind"]), Self.row(["---", "---", "---"])]
        let everyView: [any Contract.Type] = [
            AutomationElementContract.self, VisualElementContract.self, ViewContract.self,
        ]

        for tier in everyView {
            for member in Self.described(by: tier) {
                let cells = describe(member)

                lines.append(Self.row([cells[0], "[\(tier.name)](\(Self.page(of: tier)))", cells[1]]))
            }
        }

        return lines.joined(separator: "\n")
    }

    /// A row per act of every contract, with no mark: an act is marked on the
    /// page of each element that has it.
    func actTable() -> String {
        var lines = [Self.row(["Act", "Contract"]), Self.row(["---", "---"])]

        for contract in contracts {
            for member in contract.members where (member as? any DeclaredMember)?.facts.kind == .act {
                lines.append(Self.row(["`\(member.name)`", "[\(contract.name)](\(Self.page(of: contract)))"]))
            }
        }

        return lines.joined(separator: "\n")
    }

    /// Every name the contracts declare, as the platform contract lists them:
    /// the node types, then the names of the properties, the events and the
    /// acts.
    func vocabulary() -> String {
        func names(of kind: MemberFacts.Kind) -> [String] {
            Set(contracts.flatMap { contract in
                contract.members.filter { ($0 as? any DeclaredMember)?.facts.kind == kind }.map { $0.name }
            }).sorted(by: Self.inReadingOrder)
        }

        let lists: [(heading: String, names: [String])] = [
            ("Controls and structural nodes", elements.map { $0.name }.sorted(by: Self.inReadingOrder)),
            ("Properties", names(of: .property)),
            ("Events", names(of: .event)),
            ("Acts", names(of: .act)),
        ]

        return lists
            .map { "### \($0.heading)\n\n" + Self.wrapped($0.names.map { "`\($0)`" }) }
            .joined(separator: "\n\n")
    }

    /// Every contract, the tiers first.
    var contracts: [any Contract.Type] {
        tiers + elements.map { $0 as any Contract.Type }
    }

    /// The column of one host, where it has one.
    func column(of platform: String) -> Column? {
        columns.first { $0.host == platform }
    }

    /// Marks counted, each kind in the legend's order: "28 ✅ · 1 ☑️"; nothing where none is proven or planned.
    static func tallied(_ marks: [String]) -> String {
        var counts = Marks()
        for mark in marks {
            if mark == "✅" { counts.done += 1 }
            if mark == "☑️" { counts.partial += 1 }
            if mark == "–" { counts.notPlanned += 1 }
            if mark == "🧩" { counts.byApplication += 1 }
            if mark == "✓" { counts.byHost += 1 }
            if mark == "❌" { counts.failed += 1 }
        }
        return Self.counted(counts)
    }

    /// A contract's properties and events: every member but its acts.
    static func described(by contract: any Contract.Type) -> [any ContractMember] {
        contract.members.filter { ($0 as? any DeclaredMember)?.facts.kind != .act }
    }

    /// A contract's page, as the platform contract links it.
    static func page(of contract: any Contract.Type) -> String {
        (contract as? any ElementContract.Type) == nil
            ? "controls/tiers/\(contract.name).md" : "controls/\(contract.name).md"
    }

    /// A table's header: its own columns, then one per host.
    static func header(_ leading: String...) -> String {
        row(leading + platforms)
    }

    /// The rule under a header: its own columns left, the hosts' centered.
    static func rule(leading count: Int) -> String {
        row(Array(repeating: "---", count: count) + platforms.map { _ in ":---:" })
    }

    /// One table row.
    static func row(_ cells: [String]) -> String {
        "| " + cells.joined(separator: " | ") + " |"
    }

    /// Names in the order a reader looks them up: by their letters, case
    /// aside.
    static func inReadingOrder(_ first: String, _ second: String) -> Bool {
        let (a, b) = (first.lowercased(), second.lowercased())

        return a == b ? first < second : a < b
    }

    /// A list written as prose - a comma after each name, a full stop after
    /// the last - wrapped at eighty columns.
    static func wrapped(_ items: [String]) -> String {
        var lines: [String] = []
        var line = ""

        for (index, item) in items.enumerated() {
            let word = item + (index == items.count - 1 ? "." : ",")

            if line.isEmpty {
                line = word
            } else if line.count + 1 + word.count <= 80 {
                line += " " + word
            } else {
                lines.append(line)
                line = word
            }
        }

        if !line.isEmpty { lines.append(line) }

        return lines.joined(separator: "\n")
    }

    /// One table of counts: a row per element, how many members its page
    /// lists, and how many each host realizes - an element with none, its own
    /// mark - then a row a mark that counts as met, met, their sum, and what is left to the application.
    func summary(of elements: [any ElementContract.Type], heading: String, linking prefix: String) -> String {
        var lines = [
            "| \(heading) | Members | " + Self.platforms.joined(separator: " | ") + " |",
            "| --- | ---: | " + Self.platforms.map { _ in ":---:" }.joined(separator: " | ") + " |",
        ]

        var total = 0
        var totals: [String: Marks] = [:]
        for element in elements {
            let page = page(of: element)
            total += page.members
            let cells = Self.platforms.map { platform -> String in
                let marks = page.marks[platform] ?? Marks()
                totals[platform, default: Marks()].done += marks.done
                totals[platform, default: Marks()].partial += marks.partial
                totals[platform, default: Marks()].notPlanned += marks.notPlanned
                totals[platform, default: Marks()].byApplication += marks.byApplication
                totals[platform, default: Marks()].byHost += marks.byHost
                totals[platform, default: Marks()].failed += marks.failed
                // An element with no members is said by its own mark: whether the host makes it.
                guard page.members == 0 else { return Self.counted(marks) }
                return column(of: platform)?.mark(of: nil, on: element.name).mark ?? ""
            }

            lines.append("| [\(element.name)](\(prefix)\(element.name).md) | \(page.members) | "
                + cells.joined(separator: " | ") + " |")
        }

        // The sums: a row each mark that counts as met, met itself, then what is left to the application and what
        // failed, shown and not counted. A host with no mark at all shows none.
        let counted: [(label: String, count: (Marks) -> Int, members: String)] = [
            ("✅", \.done, ""), ("✓", \.byHost, ""), ("–", \.notPlanned, ""), ("**Met**", \.met, "\(total)"),
            ("🧩", \.byApplication, ""), ("❌", \.failed, ""),
        ]
        for row in counted {
            let cells = Self.platforms.map { platform -> String in
                let marks = totals[platform] ?? Marks()
                guard marks.any else { return "" }
                return row.label == "**Met**" ? "**\(row.count(marks))**" : "\(row.count(marks))"
            }
            lines.append("| \(row.label) | \(row.members) | " + cells.joined(separator: " | ") + " |")
        }

        return lines.joined(separator: "\n")
    }

    /// One host's marks on one element, counted: each kind it has, in the legend's order.
    static func counted(_ marks: Marks) -> String {
        [(marks.done, "✅"), (marks.partial, "☑️"), (marks.byHost, "✓"), (marks.notPlanned, "–"), (marks.byApplication, "🧩"),
         (marks.failed, "❌")]
            .filter { $0.0 > 0 }
            .map { "\($0.0) \($0.1)" }
            .joined(separator: " · ")
    }

    /// `text` with the block `name` holding `content`, between its markers.
    static func replacing(block name: String, in text: String, with content: String) throws -> String {
        let begin = "<!-- \(name):begin -->"
        let end = "<!-- \(name):end -->"

        guard let opening = text.range(of: begin),
              let closing = text.range(of: end, range: opening.upperBound..<text.endIndex)
        else { throw Unreadable(description: "no \(begin) … \(end) to put the rendered table between") }

        return String(text[..<opening.upperBound]) + "\n" + content + "\n" + String(text[closing.lowerBound...])
    }

    // MARK: - What the pages are rendered from

    /// The folder each host's runs write their verdicts in under `lib/StateUI/exports/marks`, by the host's column.
    static let folders = [
        "AppKit": "appkit", "UIKit": "uikit", "Android Views": "android", "WinUI 3": "winui", "GTK 4": "gtk",
        "Web": "web",
    ]

    /// Every host's column: what its runs' verdicts said, each subject once, the worst its cases gave; stale where a
    /// verdict's file names another revision than its family stands at, or none. A host none of whose runs wrote a
    /// verdict has an empty column.
    /// Design: docs/design/contracts/dictionary.md#fresh-verdicts
    static func columns() throws -> [Column] {
        let revisions = Self.revisions
        return try folders.sorted { $0.key < $1.key }.map { host, folder in
            var verdicts: [String: HostVerdict] = [:]
            var stale: Set<String> = []
            var all: [HostVerdict] = []
            for file in try Self.verdicts(folder) {
                all += file.verdicts
                if HostVerdict.isStale(file.text, family: file.family, on: folder, in: revisions) {
                    stale.formUnion(file.verdicts.map(\.subject))
                }
            }
            for verdict in HostVerdict.merged(all) {
                verdicts[verdict.subject] = verdict
            }
            return Column(host: host, verdicts: verdicts, stale: stale)
        }
    }

    /// `lib/StateUI/StateUI.Conformance/revisions.txt`: the revision each family's verdicts stand at.
    static var revisions: String {
        let url = SourceTree.repository.appendingPathComponent("lib/StateUI/StateUI.Conformance/revisions.txt")
        // No file is no revision: every family would read as standing at 1, whatever was raised.
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { preconditionFailure("no \(url.path)") }
        return text
    }

    /// The verdicts the runs of the host whose folder is `folder` wrote, file by file: the family's name - a part's
    /// file, `ItemsView-2.txt`, is its family's - what the file holds, and its verdicts.
    static func verdicts(_ folder: String) throws -> [(family: String, text: String, verdicts: [HostVerdict])] {
        let url = SourceTree.repository.appendingPathComponent("lib/StateUI/exports/marks/\(folder)")
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        var files: [(family: String, text: String, verdicts: [HostVerdict])] = []
        for file in try SourceTree.files(under: url, entering: { _ in false }).sorted() where file.hasSuffix(".txt") {
            let text = try String(contentsOf: url.appendingPathComponent(file), encoding: .utf8)
            guard let read = HostVerdict.read(text) else {
                throw Unreadable(description: "lib/StateUI/exports/marks/\(folder)/\(file) holds a line that is no verdict. "
                    + "Write it again with STATEUI_UPDATE_EXPORTS=1, through the suite of the host that writes it.")
            }
            files.append((family(ofFile: file), text, read))
        }
        return files
    }

    /// The family a verdict file is of: its name, a part's number dropped - `ItemsView-2.txt` is `ItemsView`'s.
    static func family(ofFile file: String) -> String {
        let name = file.hasSuffix(".txt") ? String(file.dropLast(4)) : file
        guard let dash = name.lastIndex(of: "-"), name[name.index(after: dash)...].allSatisfy(\.isNumber),
              name.index(after: dash) != name.endIndex
        else { return name }
        return String(name[..<dash])
    }

    /// The `on…` modifier each event is heard through, read from the sources
    /// declaring the elements' modifiers: `onClicked` hears `clicked`. A
    /// modifier hears the first event its body registers - by its token or by
    /// its member - its body running to the next function declared; one that
    /// hands its handler to a helper of its file hears what the helper registers.
    static func handlerSpellings() throws -> [String: Set<String>] {
        let kinds = memberKinds()
        let declared = try NSRegularExpression(pattern: #"public func (on\w+)\("#)
        let helper = try NSRegularExpression(pattern: #"\bfunc (\w+)\("#)
        let boundary = try NSRegularExpression(pattern: #"\bfunc\b"#)
        let token = try NSRegularExpression(pattern: #"addHandler\(\.(\w+)"#)
        let member = try NSRegularExpression(pattern: #"\b(?:addHandler|onEvent)\(\s*(\w+)\.(\w+)"#)
        let call = try NSRegularExpression(pattern: #"\b(\w+)\("#)
        var spellings: [String: Set<String>] = [:]

        for source in try SourceTree.allSources()
        where source.path.hasPrefix("Views/") || modifierSources.contains(SourceTree.name(of: source.path)) {
            let text = uncommented(source.text)
            let nsText = text as NSString
            let whole = NSRange(location: 0, length: nsText.length)
            let starts = boundary.matches(in: text, range: whole).map { $0.range.location }
            func body(of function: NSTextCheckingResult) -> NSRange {
                let end = starts.first { $0 >= NSMaxRange(function.range) } ?? nsText.length
                return NSRange(location: function.range.location, length: end - function.range.location)
            }
            /// The first event `range` registers itself.
            func registered(in range: NSRange) -> String? {
                var heard: [(at: Int, event: String)] = []
                for match in token.matches(in: text, range: range) {
                    heard.append((match.range.location, nsText.substring(with: match.range(at: 1))))
                }
                for match in member.matches(in: text, range: range) {
                    let contract = nsText.substring(with: match.range(at: 1))
                    let name = nsText.substring(with: match.range(at: 2))
                    if kinds[contract]?[name] == .event { heard.append((match.range.location, name)) }
                }
                return heard.min(by: { $0.at < $1.at })?.event
            }
            var helpers: [String: String] = [:]
            for function in helper.matches(in: text, range: whole) {
                let name = nsText.substring(with: function.range(at: 1))
                if helpers[name] == nil, let event = registered(in: body(of: function)) { helpers[name] = event }
            }

            for function in declared.matches(in: text, range: whole) {
                let range = body(of: function)
                let called = call.matches(in: text, range: NSRange(location: NSMaxRange(function.range), length: NSMaxRange(range) - NSMaxRange(function.range)))
                    .lazy.compactMap { helpers[nsText.substring(with: $0.range(at: 1))] }.first
                if let event = registered(in: range) ?? called {
                    spellings[event, default: []].insert(nsText.substring(with: function.range(at: 1)))
                }
            }
        }

        return spellings
    }

    /// The events an element takes in its initializer, read from its source as `handlerSpellings` reads the
    /// modifiers: a public initializer whose closure parameter's label names it - `action:` - and whose body registers
    /// the event, by the element its file is named for: `["Button": ["clicked": "action"]]`.
    static func initializerEvents() throws -> [String: [String: String]] {
        let kinds = memberKinds()
        let declared = try NSRegularExpression(pattern: #"(?m)^\s*public init\(([^{]*)\{"#)
        let label = try NSRegularExpression(pattern: #"(\w+): @escaping"#)
        let boundary = try NSRegularExpression(pattern: #"(?m)^\s*(?:@\w+(?:\(\w+\))? )*(?:public )?(?:func|init)\b"#)
        let member = try NSRegularExpression(pattern: #"\baddHandler\(\s*(\w+)\.(\w+)"#)
        var events: [String: [String: String]] = [:]

        for source in try SourceTree.allSources() where source.path.hasPrefix("Views/") {
            let text = uncommented(source.text)
            let nsText = text as NSString
            let whole = NSRange(location: 0, length: nsText.length)
            let starts = boundary.matches(in: text, range: whole).map { $0.range.location }
            let element = String(SourceTree.name(of: source.path).dropLast(".swift".count))

            for initializer in declared.matches(in: text, range: whole) {
                let signature = nsText.substring(with: initializer.range(at: 1))
                guard let given = label.firstMatch(in: signature, range: NSRange(location: 0, length: (signature as NSString).length))
                else { continue }
                let end = starts.first { $0 >= NSMaxRange(initializer.range) } ?? nsText.length
                let body = NSRange(location: initializer.range.location, length: end - initializer.range.location)
                for match in member.matches(in: text, range: body) {
                    let contract = nsText.substring(with: match.range(at: 1))
                    let name = nsText.substring(with: match.range(at: 2))
                    if kinds[contract]?[name] == .event {
                        events[element, default: [:]][name] = (signature as NSString).substring(with: given.range(at: 1))
                    }
                }
            }
        }

        return events
    }

    /// Each surface's native counterpart on each host, from the platform
    /// contract's "Native control mapping", read by its header:
    /// `mapping["Button"]?["AppKit"] == "`NSButton`"`.
    static func nativeMapping() throws -> [String: [String: String]] {
        let lines = try String(
            contentsOf: SourceTree.repository.appendingPathComponent("docs/platform-contract.md"), encoding: .utf8
        ).components(separatedBy: "\n")

        guard let start = lines.firstIndex(of: "## Native control mapping") else {
            throw Unreadable(description: "docs/platform-contract.md has no \"## Native control mapping\"")
        }

        var header: [String] = []
        var mapping: [String: [String: String]] = [:]

        for line in lines[(start + 1)...] {
            if line.hasPrefix("## ") { break }
            guard line.hasPrefix("|") else { continue }

            let cells = Self.cells(of: line)

            if header.isEmpty {
                header = cells
                continue
            }

            guard cells.first?.hasPrefix("`") == true else { continue }

            var named: [String: String] = [:]
            for (platform, cell) in zip(header.dropFirst(), cells.dropFirst()) {
                named[platform] = cell
            }

            for name in backticked(cells[0]) {
                mapping[name] = named
            }
        }

        return mapping
    }

    /// `ElementLayer`'s cases with what each means, read off their doc
    /// comments in ElementLayer.swift.
    static func layers() throws -> [(name: String, meaning: String)] {
        let lines = try source("ElementLayer.swift").components(separatedBy: "\n")

        guard let start = lines.firstIndex(where: { $0.hasPrefix("public enum ElementLayer") }) else {
            throw Unreadable(description: "ElementLayer.swift declares no ElementLayer")
        }

        var layers: [(name: String, meaning: String)] = []
        var doc: [String] = []

        for line in lines[(start + 1)...] {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed == "}" { break }

            if trimmed.hasPrefix("///") {
                doc.append(trimmed.dropFirst(3).trimmingCharacters(in: .whitespaces))
            } else if trimmed.hasPrefix("case ") {
                layers.append((String(trimmed.dropFirst(5)), doc.joined(separator: " ")))
                doc = []
            }
        }

        return layers
    }

    /// The first paragraph of the doc comment over a contract's declaration,
    /// as one line.
    static func documentation(of contract: any Contract.Type) throws -> String {
        let type = String(describing: contract)
        let lines = try source(try path(of: contract)).components(separatedBy: "\n")

        guard let declaration = lines.firstIndex(where: { $0.hasPrefix("public enum \(type):") }) else {
            throw Unreadable(description: "\(type).swift does not declare \(type)")
        }

        var start = declaration
        while start > 0, lines[start - 1].hasPrefix("///") {
            start -= 1
        }

        return lines[start..<declaration]
            .map { $0.dropFirst(3).trimmingCharacters(in: .whitespaces) }
            .prefix { !$0.isEmpty }
            .joined(separator: " ")
    }

    /// Where a contract is declared, under lib/StateUI/Core/Sources: the one file named for it.
    static func path(of contract: any Contract.Type) throws -> String {
        let name = "\(String(describing: contract)).swift"
        let found = try sourcePaths.get()[name] ?? []

        guard found.count == 1, let path = found.first else {
            throw Unreadable(description: "\(name) is \(found.count) files under lib/StateUI/Core/Sources")
        }

        return path
    }

    /// Every source's path under lib/StateUI/Core/Sources, by its file name, read once.
    private static let sourcePaths = Result {
        Dictionary(grouping: try SourceTree.allSources().map(\.path), by: SourceTree.name(of:))
    }

    /// A member's value as Swift spells it: a property's type, an event's
    /// payload - nothing for one that carries none - and an act's arguments
    /// and answer.
    static func value(of member: any ContractMember) -> String {
        if let property = member as? any PropertyMember {
            return spelling(of: property.valueType)
        }

        if let event = member as? any EventShape {
            return ObjectIdentifier(event.payloadType) == ObjectIdentifier(Void.self) ? "" : spelling(of: event.payloadType)
        }

        if let act = member as? any ActShape {
            let arguments = spelling(of: act.argumentsType)
            let answer = ObjectIdentifier(act.answerType) == ObjectIdentifier(Void.self) ? "Void" : spelling(of: act.answerType)

            return (arguments.hasPrefix("(") ? arguments : "(\(arguments))") + " -> " + answer
        }

        return ""
    }

    /// A type as Swift writes it where it is used: `Optional<Array<String>>`
    /// is `[String]?`.
    static func spelling(of type: Any.Type) -> String {
        var text = Substring(String(describing: type))

        return spell(&text)
    }

    private static func spell(_ text: inout Substring) -> String {
        if text.hasPrefix("(") {
            text.removeFirst()
            return "(" + list(&text, closing: ")").joined(separator: ", ") + ")"
        }

        let name = text.prefix { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "." }

        guard !name.isEmpty else { return text.popFirst().map { String($0) } ?? "" }

        text.removeFirst(name.count)

        // A tuple element's label.
        if text.hasPrefix(": ") {
            text.removeFirst(2)
            return "\(name): " + spell(&text)
        }

        guard text.hasPrefix("<") else { return String(name) }

        text.removeFirst()
        let arguments = list(&text, closing: ">")

        switch name {
        case "Optional": return arguments[0] + "?"
        case "Array": return "[\(arguments[0])]"
        case "Dictionary": return "[\(arguments[0]): \(arguments[1])]"
        default: return "\(name)<\(arguments.joined(separator: ", "))>"
        }
    }

    private static func list(_ text: inout Substring, closing: Character) -> [String] {
        var items: [String] = []

        while let first = text.first, first != closing {
            items.append(spell(&text))
            if text.hasPrefix(", ") { text.removeFirst(2) }
        }

        if !text.isEmpty { text.removeFirst() }

        return items
    }

    /// A member's notes, a line for each thing noted: "<hosts>: <note>", the hosts noting the same named together,
    /// in the columns' order.
    static func notes(_ notes: [String: String]) -> [String] {
        var said: [(hosts: [String], note: String)] = []
        for host in platforms {
            guard let note = notes[host], !note.isEmpty else { continue }
            if let index = said.firstIndex(where: { $0.note == note }) {
                said[index].hosts.append(host)
            } else {
                said.append((hosts: [host], note: note))
            }
        }
        return said.map { "\($0.hosts.joined(separator: ", ")): \($0.note)" }
    }

    /// An HTML table's head row.
    static func head(_ names: [String]) -> String {
        "<thead><tr>" + names.map { "<th>\($0)</th>" }.joined() + "</tr></thead>"
    }

    /// One subject's rows of an HTML table: its `cells`, and beneath them its `notes` across every cell but the
    /// first, which spans both. A body of its own, opened by an empty row: a viewer shading every second row of a
    /// body shades every subject's cells and leaves its notes clear.
    static func group(_ cells: [String], notes: String) -> [String] {
        guard !notes.isEmpty else { return ["<tbody><tr></tr><tr>" + cells.joined() + "</tr></tbody>"] }

        let spanned = [#"<td rowspan="2">"# + cells[0].dropFirst("<td>".count)] + cells.dropFirst()
        return [
            "<tbody><tr></tr><tr>" + spanned.joined() + "</tr>",
            #"<tr><td colspan=""# + "\(cells.count - 1)" + #"">"# + notes + "</td></tr></tbody>",
        ]
    }

    /// Markdown of a cell as HTML: its characters escaped, its backticked names as code and its links as links.
    static func html(_ markdown: String) -> String {
        var text = markdown.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
        text = text.components(separatedBy: "`").enumerated()
            .map { $0.offset % 2 == 1 ? "<code>\($0.element)</code>" : $0.element }.joined()
        let link = try? NSRegularExpression(pattern: #"\[([^\]]+)\]\(([^)]+)\)"#)
        return link?.stringByReplacingMatches(
            in: text, range: NSRange(text.startIndex..., in: text), withTemplate: #"<a href="$2">$1</a>"#) ?? text
    }

    /// A text up to the end of its first sentence.
    static func firstSentence(_ text: String) -> String {
        let characters = Array(text)

        for index in characters.indices
        where ".!?".contains(characters[index]) && (index + 1 == characters.count || characters[index + 1] == " ") {
            return String(characters[...index])
        }

        return text
    }

    /// Every library member's kind, by its contract type's name and its own.
    static func memberKinds() -> [String: [String: MemberFacts.Kind]] {
        var kinds: [String: [String: MemberFacts.Kind]] = [:]

        for contract in LibraryContracts.all {
            for case let member as any DeclaredMember in contract.members {
                kinds[String(describing: contract), default: [:]][member.name] = member.facts.kind
            }
        }

        return kinds
    }

    /// Every match of `pattern` in `text`, as its groups - nil for one that
    /// took no part.
    static func matches(_ pattern: String, in text: String) throws -> [[String?]] {
        let regex = try NSRegularExpression(pattern: pattern)

        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { match in
            (0..<match.numberOfRanges).map { Range(match.range(at: $0), in: text).map { String(text[$0]) } }
        }
    }

    /// A table row's cells, its outer pipes left out.
    static func cells(of line: String) -> [String] {
        var trimmed = line.trimmingCharacters(in: .whitespaces)

        if trimmed.hasPrefix("|") { trimmed.removeFirst() }
        if trimmed.hasSuffix("|") { trimmed.removeLast() }

        return trimmed.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    /// The names a text writes between backticks.
    static func backticked(_ text: String) -> [String] {
        text.components(separatedBy: "`").enumerated().filter { $0.offset % 2 == 1 }.map(\.element)
    }

    /// A text with every line that is only a comment left out.
    static func uncommented(_ text: String) -> String {
        text.components(separatedBy: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    /// One of the library's sources, by its name or its path under lib/StateUI/Core/Sources.
    static func source(_ path: String) throws -> String {
        try SourceTree.text(in: path)
    }

    /// Lines as a file holds them: one newline at the end, none after it.
    static func ending(_ lines: [String]) -> String {
        var text = lines.joined(separator: "\n")

        while text.hasSuffix("\n") {
            text.removeLast()
        }

        return text + "\n"
    }
}
