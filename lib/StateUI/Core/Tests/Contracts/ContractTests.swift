// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// An element's contract, and the typed roads through it: a property written as
// its declared value, an event heard as its declared values, an act called and
// answered as its declared values - each refusing a value of another shape.

import XCTest
@_spi(Host) @testable import StateUI

@MainActor
final class ContractTests: XCTestCase {
    /// A place a handler writes - a plain class captured in a test method,
    /// which is the capture that stays on this library's executor.
    private final class Heard {
        var lines: [String] = []
    }

    // MARK: - The declaration

    /// An element's contract names its node type, and its name is that type's;
    /// an application's element is realized by the application unless it says.
    func testAContractNamesItsElementAndItsMembers() {
        XCTAssertEqual(LampContract.nodeType, "Test.Lamp")
        XCTAssertEqual(LampContract.name, "Test.Lamp")
        XCTAssertEqual(LampContract.layer, .provider)
        XCTAssertTrue(LampContract.tiers.isEmpty)
        XCTAssertEqual(LampContract.members.map(\.name), [
            "signal", "brightness", "caption", "count", "tapped", "dimmed", "poked", "flash",
        ])

        XCTAssertEqual(TestDevice.name, "TestDevice")
        XCTAssertEqual(LampContract.signal.token, "Test.Lamp.signal")
        XCTAssertEqual(LampContract.tapped.token, "Test.Lamp.tapped")
        XCTAssertEqual(LampContract.flash.token, "Test.Lamp.flash")
    }

    // MARK: - A property

    /// A property crosses as the value its contract declares: a closed
    /// vocabulary as its member's number, a whole number as a number, nil as
    /// nothing.
    func testAPropertyCrossesAsItsDeclaredValue() {
        let lamp = Lamp()
            .setValue(LampContract.signal, .go)
            .setValue(LampContract.brightness, 0.5)
            .setValue(LampContract.caption, nil)
            .setValue(LampContract.count, 3)

        XCTAssertEqual(lamp.node.type, "Test.Lamp")
        XCTAssertEqual(lamp.node.properties[LampContract.signal.token], .enumeration(2))
        XCTAssertEqual(lamp.node.properties[LampContract.brightness.token], .number(0.5))
        XCTAssertEqual(lamp.node.properties[LampContract.caption.token], .nothing)
        XCTAssertEqual(lamp.node.properties[LampContract.count.token], .number(3))
    }

    /// A property is kept only where the contract declares a property of that name: an event of the same name is
    /// another member, so a property named like a button's event is left out of a button.
    func testAPropertyNamedLikeAnEventItWearsIsLeftOut() {
        let button = Button("Save").setValue(EchoContract.clicked, true)

        let patch = Renders().render(button.id("save").node)

        XCTAssertNil(patch.properties[EchoContract.clicked.token])
        XCTAssertTrue(hasComplained("Button takes no \(EchoContract.clicked.token) - its contract does not wear it"))
    }

    /// A library element keeps only what its contract wears: a member another contract declares, written on it by
    /// the generic road, reaches no host - it is left out and said once - and what it wears stays.
    func testALibraryElementLeavesOutWhatItsContractDoesNotWear() {
        let text = Text("Save")
            .setValue(ButtonContract.role, .primary)
            .onEvent(RangeElementContract.valueChanged) { _ in }
            .setValue(FontElementContract.fontSize, 20)

        let patch = Renders().render(text.id("label").node)

        XCTAssertNil(patch.properties["Button.role"])
        XCTAssertFalse(patch.eventNames.contains("RangeElement.valueChanged"))
        XCTAssertEqual(patch.properties["fontSize"], .number(20))
        XCTAssertTrue(hasComplained("Text takes no Button.role - its contract does not wear it"))
        XCTAssertTrue(hasComplained("Text takes no RangeElement.valueChanged - its contract does not wear it"))
    }

    /// What comes back from a host is the declared kind or no value at all -
    /// never a guess, and never a trap on a number that is not one.
    func testAValueBackFromTheHostIsTheDeclaredKindOrNone() {
        XCTAssertEqual(Int(memberValue: .number(2.7)), 3)
        XCTAssertNil(Int(memberValue: .number(.nan)))
        XCTAssertNil(Int(memberValue: .number(.infinity)))
        XCTAssertNil(Int(memberValue: .string("2")))
        XCTAssertEqual(LampSignal(memberValue: .enumeration(1)), .caution)
        XCTAssertNil(LampSignal(memberValue: .enumeration(7)))
        XCTAssertNil(LampSignal(memberValue: .number(1)))
        XCTAssertEqual(String?(memberValue: .nothing), .some(nil))
        XCTAssertTrue(String?(memberValue: .number(1)) == nil, "a number is not text, nor nothing")
        XCTAssertNil(Bool(memberValue: .string("true")))
    }

    /// A list crosses in the form its values' type gives it: numbers as one
    /// run, text as one list, points as one flat run of pairs.
    func testAListCrossesInItsValuesForm() {
        XCTAssertEqual([1.0, 2.5].memberValue, .numbers([1, 2.5]))
        XCTAssertEqual(["a", "b"].memberValue, .strings(["a", "b"]))
        XCTAssertEqual([Point(x: 1, y: 2), Point(x: 3, y: 4)].memberValue, .numbers([1, 2, 3, 4]))

        XCTAssertEqual([Double](memberValue: .numbers([1, 2])), [1, 2])
        XCTAssertEqual([Point](memberValue: .numbers([1, 2, 3, 4])), [Point(x: 1, y: 2), Point(x: 3, y: 4)])
        XCTAssertNil([Point](memberValue: .numbers([1, 2, 3])), "an odd run is not points")
        XCTAssertNil([String](memberValue: .numbers([1])))
    }

    /// A name crosses as a name, never as prose - the type decides: a style
    /// key, a font family, a window's kind, a kept value's key alike.
    func testANameCrossesAsAName() {
        let lamp = Lamp().setValue(StyledElementContract.style, "Card")

        XCTAssertEqual(lamp.node.properties["style"], .name("Card"))
        XCTAssertEqual(Name("Menlo").memberValue, .name("Menlo"))
        XCTAssertEqual(Name(memberValue: .name("Menlo")), "Menlo")
        XCTAssertNil(Name(memberValue: .string("Menlo")), "prose is not a name")
    }

    /// A shape, a grid's lengths, a web view's source and a drawing cross as
    /// their kind and then what that kind is made of; a kind without its
    /// parts, or one this library has none of, reads as no value.
    func testAKindCrossesInFrontOfItsParts() {
        XCTAssertEqual(BoxShape.roundedRectangle(12).memberValue, .values([.enumeration(1), .number(12)]))
        XCTAssertEqual(BoxShape.ellipse.memberValue, .values([.enumeration(2)]))
        XCTAssertEqual(BoxShape.capsule.memberValue, .values([.enumeration(3)]))
        XCTAssertEqual(
            [GridLength.automatic, .fixed(100)].memberValue,
            .values([.values([.enumeration(2), .number(1)]), .values([.enumeration(0), .number(100)])]))
        XCTAssertEqual(
            WebViewSource.address("https://example.com").memberValue,
            .values([.enumeration(0), .string("https://example.com")]))
        XCTAssertEqual(
            WebViewSource.html("<p>Hi</p>", baseAddress: nil).memberValue,
            .values([.enumeration(1), .string("<p>Hi</p>"), .nothing]))
        XCTAssertEqual(
            [Draw.fillColor(.gold)].memberValue,
            .values([.values([.enumeration(0), Color.gold.memberValue])]))

        XCTAssertNil(BoxShape(memberValue: .values([.enumeration(1)])), "a rounded rectangle without its radius")
        XCTAssertNil(GridLength(memberValue: .values([.enumeration(9), .number(1)])), "a kind with no member")
        XCTAssertNil(WebViewSource(memberValue: .values([.enumeration(1), .string("<p/>")])), "two places, not three")
    }

    /// The unions cross exactly as their parts do, and read back.
    func testTheUnionsCrossAsTheirPartsDo() {
        XCTAssertEqual(CornerRadius.uniform(8).memberValue, .number(8))
        XCTAssertEqual(
            CornerRadius.corners(topLeft: 1, topRight: 2, bottomLeft: 3, bottomRight: 4).memberValue,
            .numbers([1, 2, 3, 4]))
        XCTAssertEqual(MapRegion(center: MapLocation(latitude: 52, longitude: 21), radiusMeters: 1500).memberValue,
            .numbers([52, 21, 1500]))

        let brush = Brush.linearGradient([GradientStop(.gold, 0), GradientStop(.tomato, 1)])

        XCTAssertEqual(Material.color(.tomato).memberValue, Color.tomato.memberValue)
        XCTAssertEqual(Material.gradient(brush).memberValue, brush.memberValue)
        XCTAssertEqual(Material(memberValue: Color.tomato.memberValue), .color(.tomato))
        XCTAssertEqual(Material(memberValue: brush.memberValue), .gradient(brush))
        XCTAssertEqual(Brush(memberValue: Color.tomato.memberValue), .solidColor(.tomato), "a color state's fill")

        XCTAssertEqual(([] as SafeAreaEdges).memberValue, .enumeration(0))
        XCTAssertEqual(SafeAreaEdges([.start, .top]).memberValue, .enumeration(3))
        XCTAssertEqual(SafeAreaEdges(memberValue: .enumeration(15)), .all)
    }

    /// Every value a member holds comes back from its host form as itself -
    /// and every type a library property holds has a sample here, so a
    /// property of a type with none fails.
    func testEveryValueAMemberHoldsComesBackAsItself() {
        func comesBack<Value: HostRepresentable & Equatable>(_ value: Value) -> Bool {
            Value(memberValue: value.memberValue) == value
        }

        let adjustedAxes = [
            SplitAdjustment(orientation: .horizontal, sizes: [
                SplitElementAdjustment(element: .named("editor"), declared: .automatic, value: .fixed(112)),
                SplitElementAdjustment(element: .numbered(7), declared: .fill, value: .proportional(0.75)),
            ], slackWeight: 0),
            SplitAdjustment(orientation: .vertical, sizes: [
                SplitElementAdjustment(element: .numbered(7), declared: .proportional(2), value: .proportional(1.5)),
            ], slackWeight: 0.5),
        ]
        let surface = SplitWorkspaceArrangement(root: .branch(SplitWorkspaceBranch(
            node: SplitNodeID(rawValue: 1 << 40), orientation: .horizontal, children: [
                SplitWorkspaceChild(node: SplitNodeID(rawValue: 1), length: .automatic, minimum: 128, maximum: 260,
                                 adjusted: .fixed(200), content: .group(SplitWorkspaceGroup(
                                    node: SplitNodeID(rawValue: 1), frame: .numbered(10), header: .numbered(11), tools: .numbered(16),
                                    menu: .numbered(17), tabIDs: [SplitTabID(rawValue: 3), SplitTabID(rawValue: 1 << 33)],
                                    tabs: [.numbered(18), .named("tab")], selected: 1, content: .numbered(12),
                                    ground: .numbered(19), edge: .numbered(20)))),
                SplitWorkspaceChild(node: SplitNodeID(rawValue: 2), length: .fill, minimum: 0, maximum: nil, adjusted: nil,
                                 content: .group(SplitWorkspaceGroup(
                                    node: SplitNodeID(rawValue: 2), frame: nil, header: nil, tools: nil,
                                    menu: nil, tabIDs: [], tabs: [], selected: nil, content: nil))),
            ], dividers: [nil], slackWeight: 0.5)), inset: 5, preview: .numbered(21),
            maximized: [SplitWorkspaceMaximized(scope: nil, target: SplitNodeID(rawValue: 1)),
                        SplitWorkspaceMaximized(scope: SplitNodeID(rawValue: 1 << 40), target: SplitNodeID(rawValue: 2))],
            variant: .portrait)
        let carried = SplitWorkspacePreview(root: surface.root, focus: SplitNodeID(rawValue: 2))
        let samples: [any HostRepresentable & Equatable] = [
            true, 3, 0.5, "text", surface, carried, Name("Card"), LanguageTag("sr-Latn-RS"),
            Color.tomato, Color(light: .white, dark: .black),
            Brush.solidColor(.gold),
            Brush.linearGradient([GradientStop(.gold, 0), GradientStop(.tomato, 1)]),
            Brush.radialGradient([GradientStop(.white, 0), GradientStop(.steelBlue, 1)], radius: 0.8),
            Material.color(.tomato), Material.gradient(.linearGradient([GradientStop(.gold, 0)])),
            Material.blur(.thin.tint(.indigo)), Material.glass(.clear.tint(.indigo).isInteractive(true)),
            Material(light: nil, dark: .blur(.thick)), Blur.Thickness.ultraThick, Glass.Clarity.clear,
            Insets(start: 1, top: 2, end: 3, bottom: 4), Rect(x: 1, y: 2, width: 3, height: 4), Point(x: 5, y: 6),
            [Point(x: 1, y: 2), Point(x: 3, y: 4)] as [Point], [1, 2.5] as [Double], ["a", "b"] as [String],
            "logo.png" as ImageSource,
            ViewTransform.rotate(15).scaleX(1.2),
            SafeAreaEdges.all, SafeAreaEdges([.start, .bottom]),
            CornerRadius.uniform(8), CornerRadius.corners(topLeft: 1, topRight: 2, bottomLeft: 3, bottomRight: 4),
            WebViewSource.address("https://example.com"), WebViewSource.html("<p/>", baseAddress: nil),
            WebViewSource.html("<p/>", baseAddress: "https://example.com"),
            MapRegion(center: MapLocation(latitude: 52.25, longitude: 21.01), radiusMeters: 1500),
            MapLocation(latitude: 52.25, longitude: 21.01),
            CalendarDate(year: 2026, month: 9, day: 15), ClockTime(hour: 9, minute: 30, second: 5),
            BoxShape.rectangle, BoxShape.roundedRectangle(12), BoxShape.ellipse,
            BoxShape.capsule,
            [GridLength.automatic, .proportional(2), .fixed(100)] as [GridLength],
            GridLength.fixed(112), ElementID.named("editor"), ElementID.numbered(7), adjustedAxes,
            [Draw.fillColor(.gold)] as [DrawCommand],
            FontAttributes.italic, FontWeight.semibold, TextRole.title, PickerKind.radio, ToggleKind.checkbox,
            FontFamily.system, FontFamily.monospaced, "Inter" as FontFamily, ButtonKind.link,
            MenuOpening.click, BarButtonStyle.rounded, SplitDividerStyle.dots,
            TextDecorations(rawValue: 1),
            KeyboardShortcut("s"), KeyboardShortcut(.f5, modifiers: [.primary, .shift, .alt]),
            Area.absolute(Rect(x: 0, y: 0, width: 120, height: 40)),
            Area.proportional(Rect(x: 0.5, y: 0, width: 0.5, height: 1)), ScreenDirections.all,
            Alignment(rawValue: 1)!, TextAlignment.center, LineBreak(rawValue: 1)!, TextCase.uppercase,
            InputPurpose(rawValue: 1)!, SubmitLabel(rawValue: 1)!, Orientations.horizontal,
            MapMarkerMeaning(rawValue: 1)!, ContentMode(rawValue: 1)!, LayoutDirection(rawValue: 1)!,
            AccessibilityHeadingLevel(rawValue: 1)!, AccessibilityRole.adjustable, AccessibilityPresence.hiddenWithContents,
            ScrollIndicatorVisibility(rawValue: 1)!,
            LineCap(rawValue: 1)!, LineJoin(rawValue: 1)!,
            FillRule(rawValue: 1)!, DotShape(rawValue: 1)!, ToolbarPosition.overflow, SidebarViewPane.sidebar,
            SafeAreaEdges.top, IconSide(rawValue: 1)!, TextAndIconShown.textOnly, ButtonRole.cancel, ActionRole.destructive,
            DateFormat.medium,
            TimeFormat.medium,
            [Key.escape, "a"], MapImagery(rawValue: 1)!,
            WebNavigationKind(rawValue: 1)!, WebNavigationResult(rawValue: 1)!, GesturePhase.changed,
            Orientation.vertical,
            ItemsLayout.list(), ItemsLayout.row(spacing: 8), ItemsLayout.grid(minimumItemWidth: 120, spacing: 4),
            SelectionMode.multiple, ScrollAlignment.center, ScrollEdgeTreatment.hard, ToolbarEdge.bottom,
            LayoutBody.followsLayout(response: .milliseconds(420), damping: 0.6),
            Transition(enter: .opacity.combined(with: .translation(y: 12)), exit: .scale(0.8)).initialAppearance(true),
            PresentationSample(
                layoutFrame: Rect(x: 80, y: 40, width: 120, height: 40),
                presentationFrame: Rect(x: 60, y: 30, width: 180, height: 60),
                translation: Point(x: 10, y: 0), scaleX: 1.5, scaleY: 1.5, rotation: 0, opacity: 0.5),
            ItemsEntries(header: "h", sections: [ItemsEntries.Section("0", footer: "f", items: ["1", "2"])]),
            [0, 7, 255] as [UInt8], FileType("Page", extensions: ["html", "htm"]),
            [FileType("Text", extensions: ["txt"]), FileType("Page", extensions: ["html"])] as [FileType],
            ChosenFile(address: "C:\\Reports\\Report.html", name: "Report.html"),
        ]

        for sample in samples {
            XCTAssertTrue(comesBack(sample), "\(sample) does not come back from \(sample.memberValue) as itself")
        }

        let held = Set(samples.map { ObjectIdentifier(type(of: $0)) })
        var missing: [String] = []

        for contract in LibraryContracts.all {
            for case let member as any PropertyMember in contract.members
            where !held.contains(ObjectIdentifier(member.valueType)) {
                missing.append("\(contract.name).\(member.name) holds \(member.valueType)")
            }
        }

        XCTAssertEqual(missing, [], "a property holds a type with no sample here")
    }

    /// A list of bytes crosses as one run of bytes, not a list of numbers; a
    /// kind of file keeps each extension once, bare and in lowercase, however
    /// it was written.
    func testBytesCrossAsOneRunAndAKindOfFileKeepsBareExtensions() {
        XCTAssertEqual(([0, 255] as [UInt8]).memberValue, .bytes([0, 255]))
        XCTAssertNil([UInt8](memberValue: .values([.number(1)])))
        XCTAssertNil(UInt8(memberValue: .number(256)))
        XCTAssertEqual(FileType("Page", extensions: [".HTML", "*.htm", "html", "", "*"]).extensions, ["html", "htm"])
    }

    /// An optional value left off the end of a payload reads as nothing; a
    /// required one left off refuses the payload.
    func testAnOptionalLeftOffTheEndReadsAsNothing() {
        let omitted: Point?? = MemberValues.decode([], as: Point?.self)
        let given: Point?? = MemberValues.decode([.numbers([1, 2])], as: Point?.self)

        XCTAssertEqual(omitted, .some(nil))
        XCTAssertEqual(given, .some(Point(x: 1, y: 2)))
        XCTAssertNil(MemberValues.decode([], as: Point.self), "a value the contract requires")
        XCTAssertEqual(MemberValues.decode([.number(1)], as: Int.self, String?.self).map { "\($0.0) \($0.1 ?? "-")" },
                       "1 -")
    }

    // MARK: - An event

    /// An event's values reach its handler as the types its contract
    /// declares, one parameter for each - none for an event with nothing to
    /// say.
    func testAnEventIsHeardAsItsDeclaredValues() throws {
        let heard = Heard()
        let renders = Renders()

        let patch = renders.render(Lamp()
            .onEvent(LampContract.tapped) { index in heard.lines.append("tapped \(index)") }
            .onEvent(LampContract.dimmed) { level, on in heard.lines.append("dimmed \(level) \(on)") }
            .onEvent(LampContract.poked) { heard.lines.append("poked") }
            .node)

        renders.fire(try XCTUnwrap(patch.events?[LampContract.tapped.token]), with: [.number(2)])
        renders.fire(try XCTUnwrap(patch.events?[LampContract.dimmed.token]), with: [.number(0.5), .bool(true)])
        renders.fire(try XCTUnwrap(patch.events?[LampContract.poked.token]))
        stateUIRunJobs()

        XCTAssertEqual(heard.lines, ["tapped 2", "dimmed 0.5 true", "poked"])
    }

    /// A payload of another shape - another kind, one value too many, one
    /// missing - is refused whole: the handler never runs on a guess.
    func testAPayloadOfAnotherShapeDoesNotReachTheHandler() throws {
        let heard = Heard()
        let renders = Renders()

        let patch = renders.render(Lamp()
            .onEvent(LampContract.tapped) { index in heard.lines.append("tapped \(index)") }
            .node)

        let id = try XCTUnwrap(patch.events?[LampContract.tapped.token])
        renders.fire(id, with: [.string("2")])
        renders.fire(id, with: [.number(2), .number(3)])
        renders.fire(id, with: [])
        stateUIRunJobs()

        XCTAssertEqual(heard.lines, [])
    }

    // MARK: - An act

    /// An application's act crosses with the arguments its contract declares
    /// and answers with the values it declares.
    func testAnApplicationActIsCalledAndAnsweredAsItsDeclaredValues() async throws {
        _ = drainedActs()

        let asked = Self.begin { try await StandardEnvironment.application.call(TestDevice.battery) }
        let acts = drainedActs()
        XCTAssertEqual(acts.first?.name, "TestDevice.battery")
        XCTAssertEqual(acts.first?.arguments, [])

        await report(try completionId(in: acts), .finished([.number(0.5), .bool(true)]))
        let (level, charging) = try await asked.value
        XCTAssertEqual(level, 0.5)
        XCTAssertTrue(charging)

        let copied = Self.begin { try await StandardEnvironment.application.call(TestDevice.copy, "note") }
        let copy = drainedActs()
        XCTAssertEqual(copy.first?.name, "TestDevice.copy")
        XCTAssertEqual(copy.first?.arguments, [.string("note")])

        await report(try completionId(in: copy), .finished([]))
        try await copied.value
    }

    /// An answer of another shape fails the call, naming the act and what its
    /// contract declares.
    func testAnAnswerOfAnotherShapeThrowsNamingTheAct() async throws {
        _ = drainedActs()

        let asked = Self.begin { try await StandardEnvironment.application.call(TestDevice.battery) }
        await report(try completionId(in: drainedActs()), .finished([.string("full")]))

        do {
            _ = try await asked.value
            XCTFail("an answer of another shape was taken")
        } catch StateUIError.unreadableAnswer(let act, _, let declared) {
            XCTAssertEqual(act, "TestDevice.battery")
            XCTAssertEqual(declared, "(Double, Bool)")
        }
    }

    /// An act of an element's own goes through its handle: the element first,
    /// then the arguments its contract declares.
    func testAHandlesActPutsTheElementFirst() async throws {
        let renders = Renders()
        let lamp = Control<Lamp>()

        renders.render(stack([Lamp().control(lamp).node], id: "root"))
        _ = drainedActs()

        let asked = Self.begin { try await lamp.call(LampContract.flash, 3) }
        let acts = drainedActs()
        XCTAssertEqual(acts.first?.name, "Test.Lamp.flash")
        XCTAssertEqual(acts.first?.arguments, [.values([.string("root"), .number(1)]), .number(3)], "the element it was put on, then the times")

        await report(try completionId(in: acts), .finished([.bool(true)]))
        let flashed = try await asked.value
        XCTAssertTrue(flashed)
    }

    // MARK: - An application's event

    /// An event with no control behind it is heard as its declared values,
    /// and a raise of another shape does not reach the handler.
    func testAnApplicationEventIsHeardAsItsDeclaredValues() {
        let heard = Heard()
        let subscription = HostEvents.on(TestDevice.batteryChanged) { level, charging in
            heard.lines.append("battery \(level) \(charging)")
        }
        defer { subscription.cancel() }

        XCTAssertEqual(HostEvents.dispatch(TestDevice.batteryChanged.token, [.number(0.87), .bool(true)]), 1)
        XCTAssertEqual(HostEvents.dispatch(TestDevice.batteryChanged.token, [.number(0.87)]), 1)
        stateUIRunJobs()

        XCTAssertEqual(heard.lines, ["battery 0.87 true"])
    }

    /// Two tiers may each name an event alike: a raise of one reaches its own subscribers, never the other's.
    func testTwoTiersEventsOfOneNameAreHeardApart() {
        let heard = Heard()
        let mine = HostEvents.on(TestDevice.changed) { heard.lines.append("device") }
        let theirs = HostEvents.on(TestSync.changed) { heard.lines.append("sync") }
        defer {
            mine.cancel()
            theirs.cancel()
        }

        HostEvents.dispatch(TestDevice.changed.token, [])
        stateUIRunJobs()

        XCTAssertEqual(heard.lines, ["device"])
    }

    // MARK: - Support

    /// What a handler's body is, when it gives an answer back.
    ///
    /// Spelled as an alias because `nonisolated(nonsending)` cannot be written
    /// inline in a parameter type - the same reason EventHandler exists.
    private typealias Asking<Value> = @MainActor () async throws -> Value

    /// Starts an act and lets it reach its suspension, the way an event does:
    /// by the time this returns the act is on the act queue.
    @MainActor
    private static func begin<Value: Sendable>(_ body: @escaping Asking<Value>) -> Task<Value, Error> {
        Task.immediate { @MainActor in try await body() }
    }

    /// The completion id in a taken batch, which is what the host quotes back.
    private func completionId(in acts: [HostActCall]) throws -> Int {
        try XCTUnwrap(acts.compactMap(\.completion).first, "no completion id in \(PatchDump.text(acts))")
    }

    /// What the host does when it has finished an act: report the outcome, then
    /// run the work the resume produces.
    private func report(_ id: Int, _ reply: Reply) async {
        ReplyBuffer.current = reply
        if Renderer.shared.dispatch(id) { await settle() }
    }
}

/// A lamp of the application's own, declared the way an application declares
/// one.
private enum LampContract: ElementContract {
    static let nodeType: NodeType = "Test.Lamp"

    static let signal = ElementProperty<Self, LampSignal>("signal")
    static let brightness = ElementProperty<Self, Double>("brightness")
    static let caption = ElementProperty<Self, String?>("caption")
    static let count = ElementProperty<Self, Int>("count")
    static let tapped = ElementEvent<Self, Int>("tapped")
    static let dimmed = ElementEvent<Self, (Double, Bool)>("dimmed")
    static let poked = ElementEvent<Self, Void>("poked")
    static let flash = ElementAct<Self, Int, Bool>("flash")

    static let members: [any ContractMember] = [
        signal, brightness, caption, count, tapped, dimmed, poked, flash,
    ]
}

/// What the lamp shows: a closed vocabulary, crossing as its member's number.
private enum LampSignal: Int32, HostRepresentable {
    case stop, caution, go
}

/// The application's own acts and events with no control behind them.
private enum TestDevice: ApplicationTier {
    static let name = "TestDevice"

    static let battery = ElementAct<Self, Void, (Double, Bool)>("battery")
    static let copy = ElementAct<Self, String, Void>("copy")
    static let batteryChanged = ElementEvent<Self, (Double, Bool)>("batteryChanged")
    static let changed = ElementEvent<Self, Void>("changed")

    static let members: [any ContractMember] = [battery, copy, batteryChanged, changed]
}

/// A contract declaring a property under the name a button's event has.
private enum EchoContract: Tier {
    static let name = "TestEcho"

    static let clicked = ElementProperty<Self, Bool>("clicked")

    static let members: [any ContractMember] = [clicked]
}

/// Another tier of the application's, naming an event as the first one does.
private enum TestSync: ApplicationTier {
    static let name = "TestSync"

    static let changed = ElementEvent<Self, Void>("changed")

    static let members: [any ContractMember] = [changed]
}

/// The lamp's view: its node from its contract.
private struct Lamp: ElementView {
    var node = Node(contract: LampContract.self)
}
