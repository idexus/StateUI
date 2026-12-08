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
                "everyElementRuns(MotionLayoutContract.layout)",
            ] {
                let refused = try check(head + "registry.\(own)\n}")
                XCTAssertNotNil(refused, "an element's own member is handed to the shared machinery: \(own)")
                XCTAssertTrue(refused?.contains("Tier") == true, refused ?? "no diagnostic")
            }
            XCTAssertNil(try check(head + "registry.everyElementRaises(ViewContract.layoutFrameChanged)\n"
                + "registry.everyElementRuns(ViewContract.interaction)\n}"), "a tier's event and program")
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

    /// A panel's tools are what a page's bar takes: room stands among them; a line and any other view do not compile.
    func testAPanelsToolsAreWhatABarTakes() throws {
        try clients { check in
            let panel = { (tools: String) in
                "struct Doc: SplitItem { let name: String; var splitDomain: SplitDefaultDomain { .content } }\n"
                    + "@MainActor func panel(_ layout: Binding<SplitLayout<Doc>>) -> some View {\n"
                    + "SplitWorkspace(layout) { tab in SplitTab(tab.item.name) { Text(tab.item.name) } }\n"
                    + ".panelToolbar { _ in\n\(tools)\n}\n}"
            }
            XCTAssertNil(try check(panel("Button(\"Save\") {}\nSpacer()\nToggle(\"Pin\", isOn: State(wrappedValue: true).projectedValue)")),
                         "a bar's items and room")
            XCTAssertNotNil(try check(panel("Button(\"Save\") {}\nSeparator()")), "a line among a panel's tools compiles")
            XCTAssertNotNil(try check(panel("Rectangle()")), "a plain view among a panel's tools compiles")
        }
    }

    /// A link is a command wherever a command stands: in a menu, on a bar, in a bar's group, among a panel's tools.
    func testALinkStandsWhereACommandDoes() throws {
        try clients { check in
            let link = "Link(\"Swift\", address: \"https://www.swift.org\")"
            XCTAssertNil(try check(Self.onActor("_ = Text(\"Row\").contextMenu { \(link) }")), "in a menu")
            XCTAssertNil(try check(Self.onActor("_ = Text(\"Page\").toolbar { \(link) }")), "on a bar")
            XCTAssertNil(try check(Self.onActor("_ = Text(\"Page\").toolbar { ToolbarGroup { \(link) } }")), "in a bar's group")
            XCTAssertNil(try check(
                "struct Doc: SplitItem { let name: String; var splitDomain: SplitDefaultDomain { .content } }\n"
                    + "@MainActor func panel(_ layout: Binding<SplitLayout<Doc>>) -> some View {\n"
                    + "SplitWorkspace(layout) { tab in SplitTab(tab.item.name) { Text(tab.item.name) } }\n"
                    + ".panelToolbar { _ in \(link) }\n}"), "among a panel's tools")
        }
    }

    /// A link given its place stands where a placed command does - a bar, a bar's group, a panel's tools - and in no
    /// menu, which places nothing.
    func testAPlacedLinkStandsWhereAPlacedCommandDoes() throws {
        try clients { check in
            let link = "Link(\"Swift\", address: \"https://www.swift.org\").placement(at: .overflow)"
            XCTAssertNil(try check(Self.onActor("_ = Text(\"Page\").toolbar { \(link) }")), "on a bar")
            XCTAssertNil(try check(Self.onActor("_ = Text(\"Page\").toolbar { ToolbarGroup { \(link) } }")), "in a bar's group")
            XCTAssertNil(try check(
                "struct Doc: SplitItem { let name: String; var splitDomain: SplitDefaultDomain { .content } }\n"
                    + "@MainActor func panel(_ layout: Binding<SplitLayout<Doc>>) -> some View {\n"
                    + "SplitWorkspace(layout) { tab in SplitTab(tab.item.name) { Text(tab.item.name) } }\n"
                    + ".panelToolbar { _ in \(link) }\n}"), "among a panel's tools")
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
}
