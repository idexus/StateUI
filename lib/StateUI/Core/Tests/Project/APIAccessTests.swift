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

    /// One bar of a page's two is said by its edge on what arranges pages; a `Toolbar` among views is one
    /// bar, and a word of it with an edge does not compile.
    func testABarsEdgeIsSaidWherePagesAreArranged() throws {
        try clients { check in
            let head = "let look = State(wrappedValue: BarItemLook.glass)\n"
                + "let stack = NavigationStack(State(wrappedValue: [Int]()).projectedValue) { Text(\"a\") } destination: { _ in Text(\"b\") }\n"
                + "let bar = Toolbar { Button(\"Bold\") {} }\n_ = (look, stack, bar)\n"
            for taken in ["stack.barItemLook(.glass, at: .bottom)", "stack.barItemLook(look.projectedValue, at: .bottom)",
                          "stack.barGroupSpacing(12, at: .top)", "bar.barItemLook(.glass)", "Style<Toolbar>().barGroupSpacing(12)"] {
                XCTAssertNil(try check(Self.onActor(head + "_ = \(taken)")), "\(taken) does not compile")
            }
            for refused in ["bar.barItemLook(.glass, at: .bottom)", "Style<Toolbar>().barGroupSpacing(12, at: .bottom)",
                            "Text(\"a\").barItemLook(.glass, at: .bottom)"] {
                XCTAssertNotNil(try check(Self.onActor(head + "_ = \(refused)")), "\(refused) compiles")
            }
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

    /// A LABEL SAYS ITS PICTURE OR SAYS IT HAS NONE: a platform's icon, a file's name, a model's optional one and `nil` alike;
    /// left unsaid, it does not compile.
    func testALabelAlwaysSaysItsPicture() throws {
        try clients { check in
            let head = "let title = State(wrappedValue: \"Home\").projectedValue; let held: ImageSource? = nil; _ = (title, held)\n"
            XCTAssertNil(try check(Self.onActor(head + """
                _ = [Label("Home", icon: .home), Label("Inbox", icon: "inbox.png"), Label("Other", icon: nil),
                     Label("Model", icon: held), Label(title, icon: .home), Label(title, icon: nil),
                     Label(title, icon: "inbox.png"), Label(title, icon: held)]
                let made: @MainActor (String, ImageSource?) -> Label = Label.init(_:icon:)
                let bound: @MainActor (Binding<String>, ImageSource?) -> Label = Label.init(_:icon:)
                _ = (made("Home", .home), bound(title, held))
                """)))
            for refused in [#"Label("Home")"#, "Label(title)"] {
                let said = try check(Self.onActor(head + "_ = \(refused)"))
                XCTAssertTrue(said?.contains("missing argument for parameter 'icon'") == true, said ?? "\(refused) compiles")
            }
        }
    }

    /// A BUTTON, A TOGGLE AND A LINK TAKE ONE LABEL, with content and without, their words said straight as before: each form
    /// compiles with a closure trailing, a function by its name, an action that awaits, an `if` and a `switch` in its label.
    func testAControlTakesOneLabel() throws {
        try clients { check in
            let head = """
                enum Look { case light, dark }
                func save() {}
                func load() async throws {}
                let (title, address, on, busy) = (State(wrappedValue: "Go").projectedValue, State(wrappedValue: "a:b").projectedValue,
                                                  State(wrappedValue: true).projectedValue, true)
                let look = Look.dark
                _ = (title, address, on, busy, look)

                """
            XCTAssertNil(try check(Self.onActor(head)), "what every form below stands on")
            for forms in [[
                #"Button("Save") { save() }"#, #"Button("Save", action: save)"#, "Button(title, action: save)",
                #"Button("Load", policy: .ignoreWhileRunning) { try await load() }"#, #"Button("Card", action: save) { Text("Card") }"#,
                #"Button { save() } label: { Label("Save", icon: .save) }"#, #"Button {} label: { Label("Save", icon: .save) }"#,
                #"Button(action: save) { Label("Save", icon: .save).iconSide(.top).iconSize(32).iconSpacing(8) }.shows(.iconOnly)"#,
                #"Button(policy: .ignoreWhileRunning) { try await load() } label: { Label("Load", icon: .download) }"#,
                #"Button(policy: .ignoreWhileRunning, action: load) { Label(title, icon: nil) }"#,
                #"Button { save() } label: { Label("Card", icon: .person) } content: { HStack { Text("a"); Text("b") } }"#,
                #"Button(action: save) { Label("Card", icon: .person) } content: { Text("a"); Text("b") }"#,
                #"Button(policy: .ignoreWhileRunning, action: load) { Label("Card", icon: .person) } content: { Text("a") }"#,
                #"Button(action: save) { if busy { Label("Done", icon: .checkmark) } else { Label("Edit", icon: .edit) } }"#,
            ], [
                "Toggle(on)", "Toggle(true)", #"Toggle("Wi-Fi", isOn: on)"#, #"Toggle(title, isOn: true) { Text("Card") }"#,
                #"Toggle(isOn: on) { busy ? Label("Stop", icon: .pause) : Label("Play", icon: .play) }.kind(.button).shows(.iconOnly)"#,
                #"Toggle(isOn: true) { Label("Lock", icon: .lock) }"#,
                #"Toggle(isOn: on) { Label("Mail", icon: .mail) } content: { Text("Card") }"#,
                #"Toggle(isOn: false) { Label("Mail", icon: .mail) } content: { Text("a"); Text("b") }"#,
                #"Link("Docs", address: "a:b")"#, "Link(title, address: address)", #"Link("Docs", address: address) { Text("Card") }"#,
                #"Link(address: "a:b") { Label("Docs", icon: .link) }"#, #"Link(address: address) { Label(title, icon: .link).iconSide(.end) }"#,
                #"Link(address: "a:b") { Label("Docs", icon: .link) } content: { Text("Card") }"#,
                #"Link(address: address) { switch look { case .light: Label("a", icon: nil); case .dark: Label("b", icon: .link) } }"#,
                #"Link(address: address) { Label("Docs", icon: .link) } content: { HStack { Text("a") } }"#,
            ]] {
                XCTAssertNil(try check(Self.onActor(head + forms.map { "_ = \($0)" }.joined(separator: "\n"))))
            }
            for refused in [
                "Button(action: save) { Image(.save) }", #"Button(action: save) { HStack { Image(.save); Text("Save") } }"#,
                #"Button(action: save) { Text("Save") }"#, #"Button(action: save) { "Save" }"#,
                #"Button(action: save) { Label("a", icon: .add); Label("b", icon: .add) }"#,
                #"Button(action: save) { if busy { Label("a", icon: .add) } }"#,
                #"Button(action: save, content: { Text("Card") })"#, #"Button(action: save) { Text("Card") } content: { Text("a") }"#,
                #"Toggle(isOn: on) { Text("Lock") }"#, #"Toggle(isOn: on, content: { Text("Card") })"#,
                #"Link(address: "a:b") { Image(.link) }"#, #"Link(address: "a:b", content: { Text("Card") })"#,
                #"Button("Save", action: save).icon(.save)"#, #"Button("Save", action: save).iconSide(.top)"#,
                #"Menu("More") { Button("Up") {} }.icon(.more)"#, #"Menu("More") { Button("Up") {} }.iconSide(.top)"#,
                #"Menu { Button("Up") {} } label: { Text("More") }"#, #"Menu { Button("Up") {} } label: { "More" }"#,
                #"Toggle("Lock", isOn: on).icon(.lock)"#, #"Link("Docs", address: "a:b").iconSize(20)"#,
            ] {
                XCTAssertNotNil(try check(Self.onActor(head + "_ = \(refused)")), "\(refused) compiles")
            }
        }
    }

    /// A PICKER'S VALUE SAYS A STRING OR A LABEL, one of the two for the whole list, for a selection that may be none and one
    /// that may not; an optional among the values is a value offered. A text, both kinds, none and another view do not compile.
    func testAPickersValueSaysAStringOrALabel() throws {
        try clients { check in
            let head = """
                enum Look { case light, dark }
                func words(_ item: Int) -> String { "\\(item)" }
                func face(_ item: Int) -> Label { Label("\\(item)", icon: .home) }
                let one = State(wrappedValue: 1).projectedValue
                let maybe = State<Int?>(wrappedValue: nil).projectedValue
                let look = State<Look?>(wrappedValue: nil).projectedValue
                let title = State(wrappedValue: "One").projectedValue
                _ = (one, maybe, look, title)

                """
            XCTAssertNil(try check(Self.onActor(head)), "what every form below stands on")
            var forms: [String] = []
            for selection in ["one", "maybe"] {
                let list = "[1, 2], selection: \(selection)"
                forms += [
                    "Picker(\(list))", "Picker(\(list)) { \"\\($0)\" }", "Picker(\(list), label: words)", "Picker(\(list), label: face)",
                    "Picker(\(list)) { Label(\"\\($0)\", icon: $0 == 1 ? .home : nil) }", "Picker(\(list)) { _ in Label(title, icon: nil) }",
                    "Picker(\(list)) { item in if item == 1 { \"One\" } else { \"Two\" } }",
                    "Picker(\(list)) { item in switch item { case 1: Label(title, icon: .home); default: Label(\"b\", icon: nil) } }",
                ]
            }
            forms += ["Picker([nil, .light, .dark], selection: look)",
                      #"Picker([nil, .light, .dark], selection: look) { $0.map { "\($0)" } ?? "As the system" }"#,
                      #"Picker([nil, .light, .dark], selection: look) { look in Label("\(look as Any)", icon: nil) }"#]
            XCTAssertNil(try check(Self.onActor(head + forms.map { "_ = \($0)" }.joined(separator: "\n"))))
            for refused in [
                #"_ in Text("One")"#, #"item in if item == 1 { Label("a", icon: .home) } else { "b" }"#, "_ in",
                #"item in if item == 1 { Label("a", icon: .home) }"#, "_ -> Label? in nil", "_ in Image(.home)",
                #"item in item == 1 ? "a" : nil"#, #"_ in Button("One") {}"#,
            ] {
                XCTAssertNotNil(try check(Self.onActor(head + "_ = Picker([1, 2], selection: one) { \(refused) }")), "\(refused) compiles")
            }
            XCTAssertNotNil(try check(Self.onActor(head + "_ = Picker([1, 2], selection: one, caption: words)")))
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

    /// A style, a state's setters and a control placed on a bar are what places a picture, for an extension generic over it; an
    /// instance has no modifier for it.
    func testWhatPlacesAPictureIsKnownByItsTier() throws {
        try clients { check in
            XCTAssertNil(try check(Self.onActor("""
                func accepts<T: IconPlacementElement>(_ value: T) {}
                accepts(Style<Button>())
                accepts(Style<Link>())
                accepts(Style<Toggle>())
                accepts(Button("Save") {}.placement(at: .end))
                _ = Style<Link>().controlState(.pressed) { setters in
                    accepts(setters)
                    return setters.iconSize(22)
                }
                """)))
            for instance in ["Button(\"Save\") {}", "Link(\"Docs\", address: \"a:b\")", "Button(\"Save\") {}.placement(at: .end)"] {
                XCTAssertNotNil(try check(Self.onActor("_ = \(instance).iconSize(20)")), instance)
            }
        }
    }

    /// `import StateUI` alone shows the model's four types, by their own names and through the module's, their members too
    /// where a client asks for its imports by member; it shows no C library. Both modules together are one set of types.
    func testTheModelsTypesAreSeenThroughStateUIAlone() throws {
        try clients { check in
            XCTAssertNil(try check("""
                let day = LocalDate(year: 2026, month: 6, day: 1)
                let time: StateUI.LocalTime = LocalTime(hour: 9, minute: 30)
                let both = LocalDateTime(date: day, time: time)
                let zone: TimeZoneName = "Europe/Warsaw"
                let words = both.date.text + zone.identifier
                @MainActor func clock(_ application: ApplicationSession) -> SystemClock { application.clock }
                """))
            XCTAssertNil(try check("""
                import StateUIFoundation
                let day: StateUIFoundation.LocalDate = StateUI.LocalDate(year: 2026, month: 6, day: 1)
                func displacement(time: Double, damping: Double, angle: Double) -> Double { exp(-damping * time) * cos(angle) }
                let all = [atan2(1.0, 1), cos(1.0), exp(1.0), exp2(1.0), hypot(3.0, 4), log(1.0), log2(1.0), sin(1.0), sqrt(1.0),
                           tan(1.0), pow(2.0, 3)]
                """))
            XCTAssertNotNil(try check("let wave = sin(1.0)"), "the C library is the other module's to show")
        }
    }

    /// One `Date` in both pickers, from somebody else's model, and the halves of a `LocalDateTime` each in its own; the pair
    /// has no picker of its own.
    func testAPickerTakesAMomentOrItsOwnHalf() throws {
        let model = """
            import Foundation
            struct Appointment { var startsAt: Date; var visit: LocalDateTime }
            """
        try clients { check in
            XCTAssertNil(try check(model + """

                struct Editor: View {
                    @State private var appointment = Appointment(
                        startsAt: Date(), visit: LocalDateTime(date: LocalDate("2026-12-24")!, time: LocalTime("14:30")!))
                    var body: some View {
                        VStack {
                            DatePicker($appointment.startsAt).minimum(LocalDate("2026-01-01")!).onDateChanged { _ in }
                            TimePicker($appointment.startsAt).onTimeChanged { _ in }
                            DatePicker(appointment.startsAt)
                            DatePicker($appointment.visit.date)
                            TimePicker($appointment.visit.time)
                        }
                    }
                }
                """))
            XCTAssertNotNil(try check(model + """

                struct Editor: View {
                    @State private var visit = LocalDateTime(date: LocalDate("2026-12-24")!, time: LocalTime("14:30")!)
                    var body: some View { DatePicker($visit) }
                }
                """))
        }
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
