// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest
@_spi(Host) @testable import StateUI

/// The control dictionary - docs/controls - is the contracts and the verdicts of
/// the hosts' test runs rendered, and the verdicts are held to the contracts.
///
/// A page that differs from what `ControlDictionary` renders fails here, and so
/// does a page no contract has, and an index or a platform contract whose
/// tables are not the rendered ones. `STATEUI_UPDATE_DOCS=1` writes them all
/// and removes a page whose contract is gone - then read the diff.
///
/// The verdicts are read where they are rendered, so they are held here: a
/// line that is no verdict, and a verdict on what no contract of its element
/// declares, fail.
@MainActor
final class ControlDictionaryTests: XCTestCase {
    private static let folder = SourceTree.repository.appendingPathComponent("docs/controls")

    private static let hint = "Check the contract and the recorded host verdicts. "
        + "Run stateui repo docs update and review the diff."

    private static var updating: Bool {
        ProcessInfo.processInfo.environment["STATEUI_UPDATE_DOCS"] == "1"
    }

    // MARK: - The documents

    /// Every page is its contract rendered, and every page belongs to a
    /// contract.
    func testEveryPageIsItsContractRendered() throws {
        let pages = try ControlDictionary().pages()
        let files = try Self.files()

        if Self.updating {
            try FileManager.default.createDirectory(
                at: Self.folder.appendingPathComponent("tiers"), withIntermediateDirectories: true)

            for (path, text) in pages {
                try text.write(to: Self.folder.appendingPathComponent(path), atomically: true, encoding: .utf8)
            }

            for path in files where pages[path] == nil {
                try FileManager.default.removeItem(at: Self.folder.appendingPathComponent(path))
            }

            return
        }

        for (path, text) in pages.sorted(by: { $0.key < $1.key }) {
            guard let written = try? String(contentsOf: Self.folder.appendingPathComponent(path), encoding: .utf8)
            else {
                XCTFail("docs/controls/\(path) is missing. \(Self.hint)")
                continue
            }

            if let difference = Self.difference(written, text) {
                XCTFail("docs/controls/\(path) is not what its contract renders: \(difference). \(Self.hint)")
            }
        }

        for path in files where pages[path] == nil {
            XCTFail("docs/controls/\(path) is the page of no contract. \(Self.hint)")
        }
    }

    /// Every element and every tier has one example to open its page, and an example belongs to a contract that
    /// has a page: a contract with none or two, or an example with no page, fails here - as does a guide with none, or
    /// two of one element.
    func testEveryContractHasOneExample() {
        let library = LibraryContracts.all.map(ObjectIdentifier.init)
        let examples = ControlDictionary.examples.map { ObjectIdentifier($0.contract) }

        for contract in LibraryContracts.all {
            let count = examples.filter { $0 == ObjectIdentifier(contract) }.count
            XCTAssertEqual(count, 1, "\(contract.name) has \(count) examples in ControlDictionary+Examples.swift")
        }
        for (contract, _) in ControlDictionary.examples where !library.contains(ObjectIdentifier(contract)) {
            XCTFail("\(contract.name) has an example in ControlDictionary+Examples.swift, and no page")
        }
        let guides = ControlDictionary.guides.map { ObjectIdentifier($0.contract) }
        XCTAssertEqual(Set(guides).count, guides.count, "an element with two guides")
        for (contract, _) in ControlDictionary.guides where !library.contains(ObjectIdentifier(contract)) {
            XCTFail("\(contract.name) has a guide in ControlDictionary+Guides.swift, and no page")
        }
    }

    /// What is said by hand of how a member is written names a member there is.
    func testAMemberWrittenByAnotherRoadIsAMember() {
        let kinds = ControlDictionary.memberKinds()
        for key in ControlDictionary.writtenByAnotherRoad.keys {
            let named = key.split(separator: ".").map(String.init)
            XCTAssertNotNil(kinds[named[0]]?[named[1]], "\(key) is no member")
        }
    }

    /// Every spelling a page gives for a member can be written: a method of that name takes the labels it names, in their order -
    /// a member of a closed vocabulary by a parameter of its type - and a key read is one the element it stands under has.
    func testEverySpellingOfAMemberIsInTheAPI() throws {
        let dictionary = try ControlDictionary(), words = try ControlDictionary.memberWords.get()
        for contract in LibraryContracts.all {
            for row in try dictionary.writtenTable(of: contract).dropFirst(2) {
                let cells = row.components(separatedBy: " | ")
                guard cells.count > 2 else { continue }
                // A modifier the scan found writes the member itself; one written by hand is held to the member's type too.
                let member = cells[0].firstMatch(of: /`(\w+)`/).map { "\(contract).\($0.1)" } ?? ""
                let value = cells[2].prefixMatch(of: /`(\w+)`/).map { String($0.1) } ?? ""
                let vocabulary = ControlDictionary.writtenByAnotherRoad[member] == nil || words.cases[value] == nil ? nil : value
                for spelled in cells[1].matches(of: /`[^`]*?\.?(\w+)\(([\w:]*)\)+`/) {
                    let (name, labels) = (String(spelled.1), spelled.2.split(separator: ":").map(String.init))
                    XCTAssertTrue(
                        words.signatures[name, default: []].contains { Self.takes(labels, vocabulary, in: $0) },
                        "\(contract.name): \(spelled.0) for \(cells[0]) is no call of the API")
                }
                for read in cells[1].matches(of: /read as `\\\.(\w+)`/) {
                    XCTAssertTrue(
                        words.keys[String(read.1), default: []].contains { ControlDictionary.answers(contract, to: $0) },
                        "\(contract.name): no key \\.\(read.1) is read on it")
                }
            }
        }
    }

    /// Whether `labels` stand among `parameters` in their order, one of them taking `vocabulary` where there is one.
    private static func takes(
        _ labels: [String], _ vocabulary: String?, in parameters: [(label: String, said: String)]
    ) -> Bool {
        var rest = parameters[...], named: [String] = []
        for label in labels {
            guard let at = rest.firstIndex(where: { $0.label == label }) else { return false }
            named.append(rest[at].said)
            rest = rest[(at + 1)...]
        }
        return vocabulary.map { type in named.contains { $0.contains(type) } } ?? true
    }

    /// Every element's page and every tier's says how it is used, with an example of its own, but for the parts no application
    /// writes.
    func testEveryElementHasAGuide() {
        let guides = Dictionary(uniqueKeysWithValues: ControlDictionary.guides.map { (ObjectIdentifier($0.contract), $0.text) })
        let unguided = Set(ControlDictionary.unguided.map(ObjectIdentifier.init))

        for element in LibraryContracts.all where !unguided.contains(ObjectIdentifier(element)) {
            guard let guide = guides[ObjectIdentifier(element)] else {
                XCTFail("\(element.name) has no guide under Support/Guides: say what it is for and what can be done with it")
                continue
            }
            XCTAssertTrue(guide.hasPrefix("## "), "\(element.name)'s guide begins with a heading")
            XCTAssertTrue(guide.contains("```swift\n"), "\(element.name)'s guide shows no example")
        }
        for element in ControlDictionary.unguided {
            XCTAssertNil(guides[ObjectIdentifier(element)], "\(element.name) has a guide and is said to need none")
        }
    }

    /// The index, the platform contract and the hosts' vocabulary carry the rendered tables, each
    /// between its markers.
    func testTheIndexAndThePlatformContractCarryTheRenderedTables() throws {
        let dictionary = try ControlDictionary()

        for (path, blocks) in [("docs/controls/README.md", dictionary.indexBlocks()),
                               ("docs/platform-contract.md", dictionary.contractBlocks()),
                               ("docs/internals/host-vocabulary.md", dictionary.vocabularyBlocks())] {
            let url = SourceTree.repository.appendingPathComponent(path)
            let written = try String(contentsOf: url, encoding: .utf8)
            var rendered = written

            for (name, content) in blocks.sorted(by: { $0.key < $1.key }) {
                rendered = try ControlDictionary.replacing(block: name, in: rendered, with: content)
            }

            if Self.updating {
                try rendered.write(to: url, atomically: true, encoding: .utf8)
            } else if let difference = Self.difference(written, rendered) {
                XCTFail("\(path) does not carry the rendered tables: \(difference). \(Self.hint)")
            }
        }
    }

    /// A tier's member and an act are marked only on the page of each element that has it: where a host proves
    /// every member of every element, the platform contract's rows of tiers and of acts still carry no mark - one
    /// element may realize what another does not, and no one mark says both.
    func testATiersMemberAndAnActAreMarkedOnlyOnAnElementsPage() throws {
        var verdicts: [String: HostVerdict] = [:]
        for element in LibraryContracts.elements {
            verdicts[element.name] = HostVerdict(element: element.name, member: nil, mark: .proven)
            for contract in [element as any Contract.Type] + element.worn {
                for member in contract.members {
                    verdicts["\(element.name).\(member.name)"] = HostVerdict(
                        element: element.name, member: member.name, mark: .proven)
                }
            }
        }
        let blocks = try ControlDictionary(columns: [.init(host: "WinUI 3", verdicts: verdicts, stale: [])])
            .contractBlocks()
        let members = try XCTUnwrap(blocks["members"]).components(separatedBy: "### Elements")

        XCTAssertEqual(members.count, 2, "the members' tables: the tiers, then the elements")
        for (name, block) in [("shared", blocks["shared"]), ("acts", blocks["acts"]), ("tiers", members.first)] {
            XCTAssertFalse(try XCTUnwrap(block).contains("✅"), "the \(name) table carries a mark")
        }
        XCTAssertTrue(members.last?.contains("✅") == true, "an element's row counts what its host proved")
    }

    /// A failed mark is counted on its element's row and in the sums beside the others: no total hides a red cell.
    func testAFailedMarkIsCountedOnItsRowAndInTheSums() throws {
        var verdicts: [String: HostVerdict] = [:]
        let button = ButtonContract.self as any ElementContract.Type
        verdicts[button.name] = HostVerdict(element: button.name, member: nil, mark: .proven)
        for contract in [button as any Contract.Type] + button.worn {
            for member in contract.members {
                verdicts["\(button.name).\(member.name)"] = HostVerdict(element: button.name, member: member.name, mark: .proven)
            }
        }
        let failed = EnabledElementContract.isEnabled.name
        verdicts["\(button.name).\(failed)"] = HostVerdict(element: button.name, member: failed, mark: .failed("a made-up failure"))
        let controls = try XCTUnwrap(
            try ControlDictionary(columns: [.init(host: "WinUI 3", verdicts: verdicts, stale: [])]).indexBlocks()["controls"])
        let row = try XCTUnwrap(controls.components(separatedBy: "\n").first { $0.hasPrefix("| [Button](") })
        XCTAssertTrue(row.contains("1 ❌"), "the element's row counts the failure: \(row)")
        let sum = try XCTUnwrap(controls.components(separatedBy: "\n").first { $0.hasPrefix("| ❌ |") }, "a row of failures")
        XCTAssertTrue(sum.contains("| 1 |"), "the sums count it: \(sum)")
    }

    /// The native control mapping names every element exactly once - every
    /// page takes its native counterparts from it - and names nothing else.
    func testTheNativeMappingNamesEveryElementOnce() throws {
        let lines = try String(
            contentsOf: SourceTree.repository.appendingPathComponent("docs/platform-contract.md"), encoding: .utf8
        ).components(separatedBy: "\n")
        let start = try XCTUnwrap(lines.firstIndex(of: "## Native control mapping"))
        var named: [String] = []

        for line in lines[(start + 1)...] {
            if line.hasPrefix("## ") { break }
            guard line.hasPrefix("| `"), let first = ControlDictionary.cells(of: line).first else { continue }

            named += ControlDictionary.backticked(first)
        }

        let elements = Set(LibraryContracts.elements.map { $0.name })
        let twice = Dictionary(grouping: named) { $0 }.filter { $0.value.count > 1 }.keys.sorted()

        XCTAssertEqual(twice, [], "the mapping names these elements twice")
        XCTAssertEqual(elements.subtracting(named).sorted(), [], "the mapping names no counterpart of these elements")
        XCTAssertEqual(Set(named).subtracting(elements).sorted(), [],
                       "the mapping names these, and no element is one")
    }

    // MARK: - The verdicts

    /// Every verdict a host's run wrote is about an element, or a member a contract declares on that element,
    /// itself or through a tier it wears: a verdict on nothing marks nothing.
    func testEveryVerdictNamesAMemberOfItsElement() throws {
        var read = 0
        for (host, folder) in ControlDictionary.folders.sorted(by: { $0.key < $1.key }) {
            for verdict in try ControlDictionary.verdicts(folder).flatMap(\.verdicts) {
                read += 1
                let element = LibraryContracts.elements.first { $0.nodeType.name == verdict.element }
                let declared = element.map { element in
                    verdict.member.map { member in
                        element.worn.contains { contract in contract.members.contains { $0.name == member } }
                    } ?? true
                } ?? false
                if !declared {
                    XCTFail("lib/StateUI/exports/marks/\(folder) says \(verdict), which no contract of that element declares (\(host))")
                }
            }
        }
        XCTAssertGreaterThan(read, 10, "the verdicts read almost nothing")
    }

    /// An element a host's fresh verdicts name in one family of a tier it wears stands in every fresh family of the
    /// tiers it wears: an element joining a tier family since its verdicts were written is missing from them, which
    /// no cell shows stale until the family's revision is raised.
    func testAnElementStandsInEveryFreshFamilyOfItsTiers() throws {
        let revisions = ControlDictionary.revisions
        for (host, folder) in ControlDictionary.folders.sorted(by: { $0.key < $1.key }) {
            var named: [String: Set<String>] = [:]
            for file in try ControlDictionary.verdicts(folder) {
                if HostVerdict.isStale(file.text, family: file.family, on: folder, in: revisions) { continue }
                named[file.family, default: []].formUnion(file.verdicts.map { $0.element })
            }
            for element in LibraryContracts.elements {
                let name = element.name
                let families = element.worn.map { $0.name }.filter { $0 != name && named[$0] != nil }
                let standsIn = families.filter { named[$0]?.contains(name) == true }
                if standsIn.isEmpty { continue }
                let missing = families.filter { named[$0]?.contains(name) != true }
                XCTAssertEqual(missing, [], "\(host): \(name) stands in \(standsIn.joined(separator: ", ")) "
                    + "but not in these, whose revision was not raised as it joined them")
            }
        }
    }

    /// A mark is the run's alone, each verdict its own sign: proven ✅, never –, failed ❌, partly ◐, the driver
    /// unable ·, waiting ⏸, and nothing for a cell a run gave no verdict or said is not realized; a verdict a run of
    /// other sources gave is ⌛, with no note: what it said is no verdict of these sources.
    func testAMarkIsTheRunsVerdictAlone() {
        let column = ControlDictionary.Column(host: "WinUI 3", verdicts: [
            "Button": HostVerdict(element: "Button", member: nil, mark: .proven),
            "Button.clicked": HostVerdict(element: "Button", member: "clicked", mark: .proven),
            "Button.icon": HostVerdict(element: "Button", member: "icon", mark: .notRealized),
            "Button.pressed": HostVerdict(element: "Button", member: "pressed", mark: .failed("true expected")),
            "Button.released": HostVerdict(element: "Button", member: "released", mark: .partly("cannot hold")),
            "TextField.submitted": HostVerdict(element: "TextField", member: "submitted", mark: .cannot("submit - Keys.")),
            "TextField.text": HostVerdict(element: "TextField", member: "text", mark: .waiting(on: "TextField.x")),
            "Map": HostVerdict(element: "Map", member: nil, mark: .notPlanned(reason: "No maps.")),
            "Text": HostVerdict(element: "Text", member: nil, mark: .proven),
        ], stale: ["Text"])

        XCTAssertEqual(column.mark(of: nil, on: "Button").mark, "✅")
        XCTAssertEqual(column.mark(of: "clicked", on: "Button").mark, "✅")
        XCTAssertEqual(column.mark(of: "icon", on: "Button").mark, "")
        XCTAssertEqual(column.mark(of: "icon", on: "Button").note, "not realized")
        XCTAssertEqual(column.mark(of: "pressed", on: "Button").mark, "❌")
        XCTAssertEqual(column.mark(of: "released", on: "Button").mark, "◐")
        XCTAssertEqual(column.mark(of: "lineBreak", on: "Button").mark, "", "no verdict, no mark")
        XCTAssertEqual(column.mark(of: "submitted", on: "TextField").mark, "·")
        XCTAssertEqual(column.mark(of: "submitted", on: "TextField").note, "cannot submit - Keys.")
        XCTAssertEqual(column.mark(of: "text", on: "TextField").mark, "⏸")
        XCTAssertEqual(column.mark(of: nil, on: "Map").mark, "–")
        XCTAssertEqual(column.mark(of: nil, on: "Text").mark, "⌛")
        XCTAssertEqual(column.mark(of: nil, on: "Text").note, "")
    }

    /// Every line of `lib/StateUI/StateUI.Conformance/revisions.txt` raises a family a contract declares - on every host, or
    /// on one host a column names - to a whole number above 1: a line that raises nothing is no revision.
    func testEveryRevisionRaisesAFamily() throws {
        let hosts = Set(ControlDictionary.folders.values)
        var families = Set(LibraryContracts.elements.map { $0.nodeType.name })
        for folder in hosts { families.formUnion(try ControlDictionary.verdicts(folder).map(\.family)) }
        for line in ControlDictionary.revisions.split(whereSeparator: \.isNewline) where !line.hasPrefix("#") {
            let words = line.split(separator: " ").map(String.init)
            let raised = words.last.flatMap(Int.init).map { $0 > 1 } ?? false
            let named = words.count == 2 ? families.contains(words[0])
                : words.count == 3 && hosts.contains(words[0]) && families.contains(words[1])
            XCTAssertTrue(raised && named, "`\(line)` in lib/StateUI/StateUI.Conformance/revisions.txt raises no family")
        }
    }

    /// A part's verdict file is its family's: `ItemsView-2.txt` is `ItemsView`'s, `Button.txt` is `Button`'s.
    func testAPartsFileIsItsFamilys() {
        XCTAssertEqual(ControlDictionary.family(ofFile: "ItemsView-2.txt"), "ItemsView")
        XCTAssertEqual(ControlDictionary.family(ofFile: "VisualElement-10.txt"), "VisualElement")
        XCTAssertEqual(ControlDictionary.family(ofFile: "Button.txt"), "Button")
    }

    /// The counts say each mark's number, and what is not planned meets the contract.
    func testNotPlannedMeetsTheContractInARow() {
        XCTAssertEqual(ControlDictionary.counted(.init(done: 3, partial: 1, notPlanned: 2)), "3 ✅ · 1 ☑️ · 2 –")
        XCTAssertEqual(ControlDictionary.Marks(done: 3, partial: 1, notPlanned: 2).met, 5)
    }

    // MARK: - The contracts

    /// Every tier is worn by an element: a tier nobody wears declares members
    /// no host is ever asked for.
    func testEveryTierIsWorn() {
        for tier in LibraryContracts.tiers {
            let worn = LibraryContracts.elements.contains { element in
                element.worn.contains { ObjectIdentifier($0) == ObjectIdentifier(tier) }
            }

            XCTAssertTrue(worn, "\(tier.name) is worn by no element")
        }
    }

    /// Each event is heard through one `on…` modifier, whichever element hears
    /// it, so its row names one.
    func testEveryEventIsHeardThroughOneModifier() throws {
        for (event, spellings) in try ControlDictionary.handlerSpellings() where spellings.count > 1 {
            XCTFail("\(event) is heard through \(spellings.sorted())")
        }
    }

    /// A modifier that hands its handler to a helper of its file is the event's spelling all the same: a field's
    /// `keyPressed` is heard through `onKeyPressed`, and its row says so.
    func testAModifierHandingItsHandlerToAHelperNamesItsEvent() throws {
        XCTAssertEqual(try ControlDictionary.handlerSpellings()["keyPressed"], ["onKeyPressed"])
        let dictionary = try ControlDictionary()
        let field = dictionary.page(of: TextFieldContract.self).text
        XCTAssertTrue(field.contains("<code>onKeyPressed</code> (<code>keyPressed</code>)"), "a field's key handler")
        let divider = dictionary.page(of: SplitDividerContract.self).text
        XCTAssertFalse(divider.contains("<code>onKeyPressed</code>"), "the library's own divider offers no modifier")
    }

    /// An event an element takes in its initializer is named on its page by the initializer's label, never by a
    /// modifier the element does not offer: a button's `clicked` is its `action:`.
    func testAnEventTakenInTheInitializerIsNamedByItsLabel() throws {
        let dictionary = try ControlDictionary()
        let button = dictionary.page(of: ButtonContract.self).text
        XCTAssertTrue(button.contains("<code>action:</code> (<code>clicked</code>)"), "a button's action")
        XCTAssertFalse(button.contains("<code>onClicked</code>"), "a button offers no onClicked")
    }

    // MARK: - Support

    /// Every page the dictionary holds, by its path under docs/controls - the
    /// index left out.
    private static func files() throws -> [String] {
        let manager = FileManager.default
        let pages = try manager.contentsOfDirectory(atPath: folder.path)
            .filter { $0.hasSuffix(".md") && $0 != "README.md" }
        let tiers = try manager.contentsOfDirectory(atPath: folder.appendingPathComponent("tiers").path)
            .filter { $0.hasSuffix(".md") }
            .map { "tiers/" + $0 }

        return (pages + tiers).sorted()
    }

    /// Where a written text first parts from the rendered one; nil where they
    /// agree.
    private static func difference(_ written: String, _ rendered: String) -> String? {
        guard written != rendered else { return nil }

        let writtenLines = written.components(separatedBy: "\n")
        let renderedLines = rendered.components(separatedBy: "\n")

        for index in 0..<max(writtenLines.count, renderedLines.count) {
            let was = index < writtenLines.count ? writtenLines[index] : "(nothing)"
            let should = index < renderedLines.count ? renderedLines[index] : "(nothing)"

            if was != should {
                return "line \(index + 1) reads \"\(was)\" and should read \"\(should)\""
            }
        }

        return "they differ"
    }
}
