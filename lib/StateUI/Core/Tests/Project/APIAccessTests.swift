// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest

final class APIAccessTests: XCTestCase {
    private static let facts: [(make: String, names: [String])] = [
        ("AccessibilitySettings()", ["reducesMotion", "prefersHigherContrast", "isScreenReaderOn", "textScale"]),
        ("ApplicationInfo()", ["name", "packageName", "version", "build", "theme", "accentColor"]),
        ("ApplicationSession()", ["phase"]),
        ("Battery()", ["chargeLevel", "state", "powerSource", "energySaver"]),
        ("Connectivity()", ["networkAccess", "transports"]),
        ("DeviceDisplay()", ["width", "height", "density", "orientation", "rotation", "refreshRate"]),
        ("DeviceInfo()", ["formFactor", "platform", "model", "manufacturer", "name", "platformVersion", "isVirtual"]),
        ("Gate(.ignoreWhileRunning)", ["isBusy"]),
        ("UserLocale()", ["language", "languages", "timeZone", "uses24HourClock", "firstDayOfWeek", "isMetric", "writingDirection"]),
        ("SceneSession()", ["phase"]),
        ("Ticker(every: .seconds(1))", ["ticks", "isRunning"]),
        ("WindowSession()", ["phase"]),
    ]

    private static let settings: [(make: String, names: [String])] = [
        ("ApplicationSession()", ["theme", "accentColor", "styles", "motionLaw"]),
        ("Ticker(every: .seconds(1))", ["limit"]),
        ("WindowSession()", ["title", "x", "y", "width", "height", "minimumWidth", "minimumHeight", "maximumWidth",
                             "maximumHeight", "isMaximizable", "isMinimizable", "background"]),
    ]

    func testFactsAreReadableButHaveNoPublicWriteOrProjection() throws {
        try clients { check in
            let reads = Self.facts.flatMap { fact in fact.names.map { "_ = \(fact.make).\($0)" } }.joined(separator: "\n")
            XCTAssertNil(try check(Self.onActor(reads)), "a client can construct providers and read their facts")

            for fact in Self.facts {
                for name in fact.names {
                    let direct = try check(Self.onActor("let owner = \(fact.make); owner.\(name) = owner.\(name)"))
                    XCTAssertNotNil(direct, "\(fact.make).\(name) has a public setter")
                    XCTAssertTrue(direct?.contains("setter is inaccessible") == true, direct ?? "no diagnostic")

                    let projected = try check(Self.onActor("_ = \(fact.make).$\(name)"))
                    XCTAssertNotNil(projected, "\(fact.make).$\(name) lends a fact for writing")
                    XCTAssertTrue(projected?.contains("$\(name)") == true, projected ?? "no diagnostic")
                }
            }
        }
    }

    func testApplicationSettingsKeepTheirWritableBindings() throws {
        try clients { check in
            let writes = Self.settings.map { setting in
                "do { let owner = \(setting.make);\n"
                    + setting.names.map { "owner.$\($0).wrappedValue = owner.\($0)" }.joined(separator: "\n") + "\n}"
            }.joined(separator: "\n")
            XCTAssertNil(try check(Self.onActor(writes)))
        }
    }

    func testTheClientReadsSessionFactsOnMainActor() throws {
        try clients { check in
            let read = "func read(_ application: ApplicationSession) { _ = application.phase }"
            XCTAssertNil(try check("@MainActor " + read))
            let outside = try check(read)
            XCTAssertNotNil(outside)
            XCTAssertTrue(outside?.contains("actor-isolated") == true, outside ?? "no diagnostic")
        }
    }

    /// A control reports its change as an event of a contract it can wear: an application tier's event, which no
    /// element wears, does not compile there - where it did, every call was refused at run time.
    func testAControlReportsOnlyAnEventOfAContractItCanWear() throws {
        try clients { check in
            let tier = """
                enum NotesContract: ApplicationTier {
                    static let name = "Notes"
                    static let saved = ElementEvent<Self, Bool>("saved")
                    static let members: [any ContractMember] = [saved]
                }
                """
            let worn = "func worn(_ reports: ControlReports<ToggleContract>) {\n"
                + "reports.report(ToggleElementContract.isOn, true, as: ToggleElementContract.toggled)\n}"
            XCTAssertNil(try check(tier + "\n@MainActor " + worn), "a worn contract's event is reported")

            let stray = "func stray(_ reports: ControlReports<ToggleContract>) {\n"
                + "reports.report(ToggleElementContract.isOn, true, as: NotesContract.saved)\n}"
            let refused = try check(tier + "\n@MainActor " + stray)
            XCTAssertNotNil(refused, "an application tier's event is reported by a control")
            XCTAssertTrue(refused?.contains("WornContract") == true, refused ?? "no diagnostic")
        }
    }

    /// A host's shared machinery realizes a tier's member on every element wearing the tier; an element's own member
    /// is its registration's, and handed to the machinery does not compile - where it did, the member was realized
    /// on no element and every case of it was skipped.
    func testTheSharedMachineryTakesATiersMemberAlone() throws {
        try clients { check in
            let head = "@_spi(Host) import StateUI\n@MainActor func shared(_ registry: Registry<AnyObject>) {\n"
            XCTAssertNil(try check(head + "registry.everyElementRealizes(VisualElementContract.minimumWidth)\n}"),
                "a tier's member")
            for own in [
                "everyElementRealizes(SpacerContract.preferredWidth)", "everyElementRaises(TabViewContract.selectedTabChanged)",
                "everyElementRuns(LayoutContract.layout)",
            ] {
                let refused = try check(head + "registry.\(own)\n}")
                XCTAssertNotNil(refused, "an element's own member is handed to the shared machinery: \(own)")
                XCTAssertTrue(refused?.contains("Tier") == true, refused ?? "no diagnostic")
            }
            XCTAssertNil(try check(head + "registry.everyElementRaises(ViewContract.tapped)\n"
                + "registry.everyElementRuns(ViewContract.interaction)\n}"), "a tier's event and program")
        }
    }

    /// A picker's value says exactly one view, its words with a picture or without: a value left without one, two of them and
    /// another control do not compile.
    func testAPickersValueSaysOneLabelOrText() throws {
        try clients { check in
            func picker(_ said: String) -> String {
                Self.onActor("""
                    let one = State(wrappedValue: 1)
                    _ = Picker([1, 2], selection: one.projectedValue) { item in
                    \(said)
                    }
                    """)
            }
            XCTAssertNil(try check(picker(#"if item == 1 { Label("One", icon: .home) } else { Text("Two") }"#)))
            for refused in [
                #"if item == 1 { Text("One") }"#, #"Text("One"); Text("Two")"#, #"Button("One") {}"#,
            ] {
                XCTAssertNotNil(try check(picker(refused)), "\(refused) compiles")
            }
        }
    }

    /// A bar takes room and no line - its groups stand apart already - and a group of a bar takes neither: neither
    /// compiles there.
    func testABarTakesRoomAndNoLine() throws {
        try clients { check in
            let page = { (bar: String) in "@MainActor func page() -> some View {\nText(\"Page\").toolbar {\n\(bar)\n}\n}" }
            XCTAssertNil(try check(page("Button(\"Save\") {}\nSpacer()")), "room on a bar")
            XCTAssertNotNil(try check(page("Button(\"Save\") {}\nSeparator()")), "a line on a bar compiles")
            XCTAssertNotNil(try check(page("ToolbarGroup {\nButton(\"Save\") {}\nSpacer()\n}")), "room in a group compiles")
        }
    }

    /// A link is a command wherever a command stands: in a menu, on a bar, in a bar's group.
    func testALinkStandsWhereACommandDoes() throws {
        try clients { check in
            let link = "Link(\"Swift\", address: \"https://www.swift.org\")"
            XCTAssertNil(try check(Self.onActor("_ = Text(\"Row\").contextMenu { \(link) }")), "in a menu")
            XCTAssertNil(try check(Self.onActor("_ = Text(\"Page\").toolbar { \(link) }")), "on a bar")
            XCTAssertNil(try check(Self.onActor("_ = Text(\"Page\").toolbar { ToolbarGroup { \(link) } }")), "in a bar's group")
        }
    }

    /// A link given its place stands where a placed command does - a bar or a bar's group - and in no
    /// menu, which places nothing.
    func testAPlacedLinkStandsWhereAPlacedCommandDoes() throws {
        try clients { check in
            let link = "Link(\"Swift\", address: \"https://www.swift.org\").placement(at: .overflow)"
            XCTAssertNil(try check(Self.onActor("_ = Text(\"Page\").toolbar { \(link) }")), "on a bar")
            XCTAssertNil(try check(Self.onActor("_ = Text(\"Page\").toolbar { ToolbarGroup { \(link) } }")), "in a bar's group")
            XCTAssertNotNil(try check(Self.onActor("_ = Text(\"Row\").contextMenu { \(link) }")), "a placed link in a menu compiles")
        }
    }

    private static func onActor(_ source: String) -> String {
        "@MainActor func client() {\n\(source)\n}"
    }

    private func clients(_ body: (_ check: (String) throws -> String?) throws -> Void) throws {
        let modules = try XCTUnwrap(APISurfaceTests.builtModules())
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("stateui-api-clients-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: scratch) }
        let file = scratch.appendingPathComponent("Client.swift")
        var arguments = ["-typecheck", "-swift-version", "6", "-warnings-as-errors", "-I", modules.path,
                         "-target", try APISurfaceTests.triple(), "-module-cache-path", scratch.appendingPathComponent("cache").path,
                         file.path]
        if let sdk = try APISurfaceTests.sdk() { arguments += ["-sdk", sdk] }
        try body { source in
            try ("import StateUI\n" + source + "\n").write(to: file, atomically: true, encoding: .utf8)
            do {
                _ = try APISurfaceTests.run("swiftc", arguments)
                return nil
            } catch let error as NSError where error.domain == "StateUI.Compiler" {
                return error.userInfo[NSDebugDescriptionErrorKey] as? String ?? error.description
            }
        }
    }

    /// AN EXTENSION'S OWN ITEM TAKES ITS PLACE as the library's do, and keeps what it wears: what a `ToolbarItem` asks is
    /// all a place asks.
    func testAnExtensionsItemTakesItsPlaceAndKeepsWhatItWears() throws {
        try clients { check in
            let item = "struct Scan: ToolbarItem, ActionElement {\nvar node = Node(contract: ToolbarButtonContract.self)\n}\n"
            let bar = { (written: String) in item + Self.onActor("_ = Text(\"Page\").toolbar { \(written) }") }
            XCTAssertNil(try check(bar("Scan()")), "standing as itself")
            XCTAssertNil(try check(bar("Scan().placement(at: .overflow)")), "given its place")
            XCTAssertNil(try check(bar("Scan().placement(at: .overflow).role(.destructive)")), "its tier after its place")
        }
    }
}
