// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What a REGISTRATION looks like in a patch, and the two guards that keep the
// driven surface and the flown surface in step.
//
// A registration is the whole of what a driven property ever says: once, and
// then the value moves on the image where no patch can see it. So these
// assertions are the contract for the one field that decides whether the host
// reads a property off its own frames or off the tree.

import XCTest
@_spi(Host) @testable import StateUI

@MainActor
final class DrivenPatchTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()

        // The numbering starts over, so these patches are the same whichever
        // test read them first: a state's number is issued from a counter the
        // whole process shares. See Renderer+Cycle.swift.
        Renderer.shared.clearStates()
    }

    /// Wraps a view the way a render is rooted - the application, its scene,
    /// the window launch opens and a page - so the patch is a whole render
    /// rather than a fragment.
    private func rooted(_ content: Node) -> Node {
        var launched = Node(type: "Window", children: [
            Node(type: "Page", children: [content]),
        ])
        launched.id = StructuralKey.window(kind: nil, serial: 1)

        var scene = Node(type: "Scene", children: [launched])
        scene.id = StructuralKey.scene("1")

        return Node(type: "Application", children: [scene])
    }

    /// The page of a first render of `content`: what stands under it is the
    /// content, `.numbered(3)` first.
    private func page(_ content: Node) throws -> HostPatch {
        try XCTUnwrap(Differ().reconcile(nil, with: rooted(content)).patch
            .at(.scene("1"), .window(1), .numbered(2)))
    }

    /// The registrations of the element at `path` below `page`.
    private func ties(_ page: HostPatch, _ path: ElementID...) -> [PropertyKey: HostStateAttachment] {
        page.at(path)?.driven?.attachments ?? [:]
    }

    /// Each of `properties` tied to one state, one way, on one channel, its lanes read as `laneKind`.
    private func tied(
        _ properties: [PropertyKey], to state: Int32, _ direction: AttachmentDirection, _ door: AttachmentDoor,
        _ laneKind: LaneKind?
    ) -> [PropertyKey: HostStateAttachment] {
        Dictionary(uniqueKeysWithValues: properties.map {
            ($0, HostStateAttachment(state: state, direction: direction, door: door, laneKind: laneKind))
        })
    }

    /// The ties a state the card is in covers, as its patch says them.
    private func covered(_ card: HostPatch) -> [PropertyKey]? {
        switch card.driven {
        case .replace(_, let covered)?: covered
        case .cover(let covered)?: covered
        case nil: nil
        }
    }

    // MARK: - The registrations

    /// A STATED VALUE, A CONTROL STATE AND A DRIVEN STATE ON ONE PROPERTY, which is the
    /// pair the whole design turns on: the value crosses as a value, the
    /// registration says the host also reads that property off a driven state, and
    /// neither is a complaint about the other. A state the control is in crosses
    /// as its value, the tie beside it, and names the property it covers.
    func testADrivenPropertyBesideAStatedValueCrossesAsBoth() throws {
        let fade = State(wrappedValue: 1.0)

        func card(enabled: Bool) throws -> (patch: HostPatch, card: HostPatch) {
            let page = try page(
                ZStack { Text("dimmed") }
                    .opacity(0.5)
                    .opacity(fade.projectedValue)
                    .isEnabled(enabled)
                    .controlState(.disabled) { $0.opacity(0.1) }
                    .node)
            return (page, try XCTUnwrap(page.at(.numbered(3))))
        }

        let enabled = try card(enabled: true)
        XCTAssertEqual(enabled.card.properties["opacity"], .number(0.5), "the stated value crosses as a value")
        XCTAssertEqual(ties(enabled.patch, .numbered(3)), tied(["opacity"], to: 1, .inOut, .animated, .number))
        XCTAssertEqual(covered(enabled.card), [], "a stated value covers nothing: the state's value shows")

        let disabled = try card(enabled: false)
        XCTAssertEqual(disabled.card.properties["opacity"], .number(0.1), "and the state's in its place")
        XCTAssertEqual(ties(disabled.patch, .numbered(3)), tied(["opacity"], to: 1, .inOut, .animated, .number))
        XCTAssertEqual(covered(disabled.card), ["opacity"], "a control state's setter covers the tie")
    }

    /// NORMAL'S SETTER COVERS THE TIE IT SETS while nothing else holds: what a state lays is what it covers, Normal
    /// included, so the setter shows rather than the binding.
    func testANormalSetterCoversTheTieItSets() throws {
        let fade = State(wrappedValue: 1.0)
        let page = try page(
            ZStack { Text("dimmed") }
                .opacity(fade.projectedValue)
                .controlState(.normal) { $0.opacity(0.9) }
                .node)
        let card = try XCTUnwrap(page.at(.numbered(3)))

        XCTAssertEqual(card.properties["opacity"], .number(0.9), "Normal's setter is laid")
        XCTAssertEqual(covered(card), ["opacity"], "and covers the tie it sets")
    }

    /// THE FIVE SHAPES A BINDING TAKES ON A PROPERTY, as a host is handed them: an animated value
    /// from a plain number (`font(size: $size)`), a plain flag the host sets
    /// (`isVisible($shown)`), words (`placeholder($hint)`), a plain choice the
    /// host sets and reports (`isOn($on)`), and a
    /// MEMBER (`horizontalAlignment($side)`), which crosses as its number and is
    /// resolved by the host into the platform's own member. A host is held to
    /// landing each of them.
    func testEveryShapeOfABoundPropertyRegistersItsChannel() throws {
        let size = State(wrappedValue: 14.0)
        let shown = State(wrappedValue: true)
        let hint = State(wrappedValue: "Type here")
        let on = State(wrappedValue: false)
        let side = State(wrappedValue: Alignment.center)

        let page = try page(
            VStack {
                Text("bound")
                    .font(size: size.projectedValue)
                    .isVisible(shown.projectedValue)
                    .horizontalAlignment(side.projectedValue)
                TextField()
                    .placeholder(hint.projectedValue)
                Toggle(on.projectedValue).kind(.switch)
            }
            .node)

        // Numbered in the walk, and within one element in the names' order.
        XCTAssertEqual(
            ties(page, .numbered(3), .numbered(4)),
            tied(["fontSize"], to: 1, .inOut, .animated, .number)
                .merging(tied(["horizontalAlignment"], to: 2, .out, .plain, .choice)) { $1 }
                .merging(tied(["isVisible"], to: 3, .out, .plain, .bool)) { $1 })
        XCTAssertEqual(ties(page, .numbered(3), .numbered(5)), tied(["placeholder"], to: 4, .out, .text, nil))
        XCTAssertEqual(ties(page, .numbered(3), .numbered(6)), tied(["isOn"], to: 5, .inOut, .plain, .bool))
    }

    /// Every one of the thirty twins, on one element each of the tiers they
    /// live on - so a modifier that compiles and writes the wrong token fails
    /// here rather than surprising a device.
    func testEveryDrivenModifierRegistersItsProperty() throws {
        let number = State(wrappedValue: 0.5)
        let color = State(wrappedValue: Color(hex: 0x102030))
        let inset = State(wrappedValue: Insets(4))

        let card = ZStack {
            Text("words")
                .font(size: number.projectedValue)
                .textColor(color.projectedValue)
                .letterSpacing(number.projectedValue)
        }
        .opacity(number.projectedValue)
        .background(color.projectedValue)
        .width(number.projectedValue)
        .height(number.projectedValue)
        .minimumWidth(number.projectedValue)
        .minimumHeight(number.projectedValue)
        .maximumWidth(number.projectedValue)
        .maximumHeight(number.projectedValue)
        .rotation(number.projectedValue)
        .rotationX(number.projectedValue)
        .rotationY(number.projectedValue)
        .scale(number.projectedValue)
        .scaleX(number.projectedValue)
        .scaleY(number.projectedValue)
        .translationX(number.projectedValue)
        .translationY(number.projectedValue)
        .pivotX(number.projectedValue)
        .pivotY(number.projectedValue)
        .margin(inset.projectedValue)
        .padding(inset.projectedValue)
        .lineWidth(number.projectedValue)

        let shape = Rectangle()
            .lineWidth(number.projectedValue)
            .dashPhase(number.projectedValue)
            .miterLimit(number.projectedValue)

        // A Button for the outline the mixin is about, and a TextField for the
        // placeholder - neither of them a layout's.
        let button = Button("press")
            .lineWidth(number.projectedValue)

        let entry = TextField("").placeholderColor(color.projectedValue)

        // And the one modifier that is a control's own rather than a tier's.
        let box = Rectangle()
            .fill(color.projectedValue)

        let page = try page(VStack { card; shape; button; entry; box }.spacing(number.projectedValue).node)

        // The number is state 1, the color 2 and the insets 3, in the walk.
        XCTAssertEqual(ties(page, .numbered(3)), tied(["StackElement.spacing"], to: 1, .inOut, .animated, .number))
        XCTAssertEqual(
            ties(page, .numbered(3), .numbered(4)),
            tied([
                "VisualElement.height", "VisualElement.maximumHeight", "VisualElement.maximumWidth",
                "VisualElement.minimumHeight", "VisualElement.minimumWidth", "opacity",
                "pivotX", "pivotY", "rotation", "rotationX", "rotationY", "scale", "scaleX", "scaleY",
                "BorderElement.lineWidth", "translationX", "translationY", "VisualElement.width",
            ], to: 1, .inOut, .animated, .number)
                .merging(tied(["background"], to: 2, .inOut, .animated, .color)) { $1 }
                .merging(tied(["margin", "padding"], to: 3, .inOut, .animated, .number)) { $1 })
        XCTAssertEqual(
            ties(page, .numbered(3), .numbered(4), .numbered(5)),
            tied(["letterSpacing", "fontSize"], to: 1, .inOut, .animated, .number)
                .merging(tied(["textColor"], to: 2, .inOut, .animated, .color)) { $1 })
        XCTAssertEqual(
            ties(page, .numbered(3), .numbered(6)),
            tied(["dashPhase", "miterLimit", "Shape.lineWidth"], to: 1, .inOut, .animated, .number))
        XCTAssertEqual(
            ties(page, .numbered(3), .numbered(7)),
            tied(["BorderElement.lineWidth"], to: 1, .inOut, .animated, .number))
        XCTAssertEqual(ties(page, .numbered(3), .numbered(8)), tied(["placeholderColor"], to: 2, .inOut, .animated, .color))
        XCTAssertEqual(ties(page, .numbered(3), .numbered(9)), tied(["fill"], to: 2, .inOut, .animated, .color))
    }

    /// Text, which has no lanes and no channel: it is written when it changes
    /// and never animated.
    func testDrivenTextRegistersTheTextChannel() throws {
        let caption = State(wrappedValue: "60%")

        let page = try page(VStack {
            Text(caption.projectedValue)
            Button(caption.projectedValue)
            Link(caption.projectedValue, address: "https://www.swift.org")
        }.node)

        for view in [ElementID.numbered(4), .numbered(5), .numbered(6)] {
            XCTAssertEqual(ties(page, .numbered(3), view), tied(["text"], to: 1, .out, .text, nil))
        }
        XCTAssertNil(page.at(.numbered(3), .numbered(4))?.properties["text"], "and no value beside it")
        XCTAssertEqual(page.at(.numbered(3), .numbered(6))?.properties["address"], .string("https://www.swift.org"),
                       "a link's address written beside its words' state")
    }

    /// A field the user types into: the same text door, both ways.
    func testATwoWayTextRegistersBothWays() throws {
        let name = State(wrappedValue: "Ada")

        let page = try page(VStack {
            // A handler BESIDE the state, so the host side can prove the
            // state's own words raise no event.
            TextField(name.projectedValue).onTextChanged { _ in }
            TextEditor(name.projectedValue)
            SearchField(name.projectedValue)
        }.node)

        for field in [ElementID.numbered(4), .numbered(5), .numbered(6)] {
            XCTAssertEqual(ties(page, .numbered(3), field), tied(["text"], to: 1, .inOut, .text, nil))
        }
        XCTAssertEqual(page.at(.numbered(3), .numbered(4))?.eventNames, ["textChanged"])
    }

    /// A day and a time the user picks: three lanes each, plain, both ways.
    func testAPickedDayAndTimeRegisterPlainBothWays() throws {
        let due = State(wrappedValue: CalendarDate(year: 2026, month: 8, day: 2))
        let alarm = State(wrappedValue: ClockTime(hour: 9, minute: 30, second: 5))

        let page = try page(VStack {
            DatePicker(due.projectedValue).onDateChanged { _ in }
            TimePicker(alarm.projectedValue)
        }.node)

        XCTAssertEqual(ties(page, .numbered(3), .numbered(4)), tied(["date"], to: 1, .inOut, .plain, .number))
        XCTAssertEqual(page.at(.numbered(3), .numbered(4))?.eventNames, ["dateChanged"])
        XCTAssertEqual(ties(page, .numbered(3), .numbered(5)), tied(["time"], to: 2, .inOut, .plain, .number))
    }

    /// The two-way inputs, whose value the user can move as well.
    func testADrivenInputRegistersAChannel() throws {
        let level = State(wrappedValue: 0.5)
        let steps = State(wrappedValue: 3.0)

        let page = try page(VStack {
            Slider(level.projectedValue)
            Stepper(steps.projectedValue)
        }.node)

        XCTAssertEqual(ties(page, .numbered(3), .numbered(4)), tied(["value"], to: 1, .inOut, .animated, .number))
        XCTAssertEqual(ties(page, .numbered(3), .numbered(5)), tied(["value"], to: 2, .inOut, .animated, .number))
    }

    /// ONE STATE, TWO SINKS: a value the user drags and a size that rides the
    /// same number.
    ///
    /// The pair is what a report has to reach BOTH of - the control the user
    /// touched already shows the new value, and the other one has heard
    /// nothing at all unless somebody tells it.
    func testTwoControlsCanRideOneDrivenValue() throws {
        let level = State(wrappedValue: 0.5)

        let page = try page(VStack {
            Slider(level.projectedValue)
            Rectangle().width(level.projectedValue)
        }.node)

        XCTAssertEqual(ties(page, .numbered(3), .numbered(4)), tied(["value"], to: 1, .inOut, .animated, .number))
        XCTAssertEqual(ties(page, .numbered(3), .numbered(5)), tied(["VisualElement.width"], to: 1, .inOut, .animated, .number))
    }

    /// A LAYOUT PLACED BY DRIVEN STATE, which says where its views go and nothing
    /// else: one registration on the layout, and not one of the twelve
    /// properties of a placement on any child of it.
    ///
    /// The wrapper around each face is the library's own and is always there,
    /// shaded or not - which is what keeps the host's writes off the author's
    /// view. A shaded run wraps two, the shade second.
    func testAPlacementLayoutRegistersOnTheLayoutAlone() throws {
        let page = try page(
            PlacementLayout(["a", "b"], parameters: State(wrappedValue: 0.0).projectedValue) { Text($0) } placements: { _, _ in [] }
                .shade {
                    Rectangle()
                        .fill(.black)
                }
                .node)
        let layout = try XCTUnwrap(page.subtree.first { $0.type == .placementLayout })
        let ties = layout.driven?.attachments ?? [:]

        XCTAssertNotNil(layout.program, "the run and its room go through the layout's program")
        XCTAssertNil(ties[.area])
        XCTAssertNil(ties[.layoutFrame])
        XCTAssertEqual(ties[.parameters]?.door, .animated, "the phase worn, so the host animates it")
        XCTAssertEqual(ties[.parameters]?.direction, .inOut)
        XCTAssertEqual(layout.children.map(\.type), [.grid, .grid], "each face wrapped")
        XCTAssertEqual(layout.children.prefix(2).map(\.children.count), [2, 2], "the face, then its shade")
        XCTAssertTrue(
            layout.children.prefix(2).flatMap(\.subtree).allSatisfy { $0.driven == nil },
            "not one property of a placement on any child")
    }

    /// THE NUMBERS ARE THE WALK'S, and within one element the property NAMES':
    /// asking a state for its number is what issues one, and a Dictionary has no
    /// order at all - Swift salts its hashing per process, so numbering them as
    /// they happen to be stored would give one tree different numbers in two
    /// runs, and a test names them.
    ///
    /// Written the other way round from the order they come out in, so the
    /// sort is what the assertion is about.
    func testTwoDrivenPropertiesOnOneElementNumberInTheOrderTheirNamesDo() {
        let moved = State(wrappedValue: 0.0)
        let faded = State(wrappedValue: 1.0)
        let differ = Differ()

        _ = differ.reconcile(
            nil,
            with: rooted(Text("x").translationX(moved.projectedValue).opacity(faded.projectedValue).node))

        XCTAssertEqual(faded.number, 1, "opacity sorts before translationX")
        XCTAssertEqual(moved.number, 2)
    }

    // MARK: - The guards

    /// EVERY PROPERTY THE HOST ANIMATES IS ONE THE TREE CAN DESCRIBE, over a value
    /// the host has a blend for.
    ///
    /// An animated twin for a property nothing declares, or over a value nothing
    /// interpolates, would compile and then do nothing at all - which is the
    /// one failure this library refuses to ship. Read off the source: every
    /// `animated(.x, by:)` - or `twin(SomeContract.x, by:)` over a value the
    /// host animates - under a `public func x(_ state: Binding<T>)`.
    func testEveryAnimatedModifierNamesACarriedPropertyOfTheSameName() throws {
        let sources = try SourceTree.allSources()

        var animated: [(name: String, type: String)] = []
        var values: Set<String> = []

        for source in sources {
            var signature: (name: String, type: String)?

            // Line by line, deliberately: a scan over a whole file would read
            // from one declaration's "public func " to a LATER one's and come
            // back with everything in between.
            for line in source.text.split(separator: "\n") {
                let written = String(line)

                values.formUnion(written.occurrences(between: "public func ", and: "(_ value:"))

                // Each declaration starts afresh, so a body is never read as an earlier signature's - an internal
                // one's included, which no application meets.
                if written.contains("func "), !written.contains("public func ") {
                    signature = nil
                } else if let name = written.occurrences(between: "public func ", and: "(").first {
                    let type = written.occurrences(between: "Binding<", and: ">").first
                    signature = type.map { (name, $0) }
                } else if let property = written.occurrences(between: "animated(", and: ",").first,
                          property.hasPrefix(".")
                            || property.split(separator: ".").first?.hasSuffix("Contract") == true,
                          let signature {
                    animated.append(signature)
                } else if written.contains("twin("), let signature, Self.animatedTypes.contains(signature.type) {
                    animated.append(signature)
                }
            }
        }

        XCTAssertGreaterThan(
            animated.count, 20, "the scan found too few animated modifiers to be reading the right thing")

        // What the host has a blend for, and the whole of it - a number, a
        // color, a thickness, and a POINT, which is the scroller's offset:
        // two lanes the host carries by the scroller's own key rather than by
        // a property's type, the platform declaring no settable property for
        // it.
        let carried = Self.animatedTypes

        // THE ONE WALKED MODIFIER WITH NO DESCRIBED TWIN. A scroller's offset
        // is a property the platform keeps read-only - a scroller reports
        // where it stands and has no setter worth writing to - so there is nothing for
        // the tree to describe and the state is its only spelling, both ways.
        let stateOnly: Set<String> = ["scrollOffset"]

        for modifier in animated {
            XCTAssertTrue(
                carried.contains(modifier.type),
                "`\(modifier.name)` is animated from \(modifier.type), which nothing carries")
            XCTAssertTrue(
                values.contains(modifier.name) || stateOnly.contains(modifier.name),
                "`\(modifier.name)` is animated but no modifier of that name takes a value")
        }
    }

    /// What the host has a blend for, and the whole of it - a number, a color, a thickness, and a point.
    private static let animatedTypes: Set<String> = ["Double", "Color", "Insets", "Point"]

    /// A VALUE MODIFIER'S TWIN IS DECIDED BY ITS CONTRACT. Every twin goes through `twin(_:by:)` or
    /// `twin(_:carrying:)`, which animate the value where its member travels and set it as it stands where it does
    /// not; an `animated(` or a `plain(` written straight would be a second owner of that choice, which is how a
    /// grid's spacing came to jump where a stack's glides. A control's own value, carried both ways (`direction:`), and
    /// the values the host animates by a key of their own stand apart.
    func testEveryTwinIsDecidedByItsContract() throws {
        let ownValues = [
            "animated(.scrollOffset,", "animated(RangeElementContract.value.token,", "animated(RangeElementContract.value.token,",
            "animated(ColorPickerContract.color.token,",
        ]
        var bypassing: [String] = []

        // The helpers themselves, where the choice is made, stand apart.
        for (path, text) in try SourceTree.allSources()
        where path.contains("Views") && !path.hasSuffix("PropertyContainer+Bindings.swift") {
            for line in text.split(whereSeparator: \.isNewline) {
                let written = line.trimmingCharacters(in: .whitespaces)
                guard written.hasPrefix("animated(") || written.hasPrefix("plain(") || written.hasPrefix(": plain(")
                        || written.contains("$0.animated(") || written.contains("$0.plain("),
                      !written.contains("direction:"),
                      !ownValues.contains(where: { written.contains($0) })
                else { continue }
                bypassing.append("\(path.split(separator: "/").last ?? ""): \(written)")
            }
        }

        XCTAssertEqual(bypassing, [], "a twin decides animated or plain itself; go through twin(_:by:)")
    }

    /// ONE SPELLING PER ROAD, and `move(to:_:)` is the CHANNEL's.
    ///
    /// A value the HOST animates is SENT - `try $fade.motionChannel?.move(to: …)`, awaited,
    /// because there is something animating it to answer when it arrives. A
    /// value the TREE holds is moved by ASSIGNMENT: the differ writes a
    /// transition beside it and the host carries the control there, with
    /// nobody waiting.
    ///
    /// Read from the source rather than written out here, because what this
    /// holds is that no SECOND declaration stands - on `Binding`, say, as a
    /// synonym for assignment that answers `true` for a walk nothing walks.
    func testAValueIsSentThroughItsChannelByOneSpellingOnly() throws {
        let sources = try SourceTree.allSources()
        var declared: [(file: String, line: String)] = []

        for source in sources {
            for line in source.text.split(separator: "\n") where line.contains("func move(to") {
                declared.append((source.path, String(line).trimmingCharacters(in: .whitespacesAndNewlines)))
            }
        }

        XCTAssertEqual(
            declared.count, 2, "the channel's two - with a law and without - and no other: \(declared)")
        XCTAssertEqual(
            Set(declared.map { SourceTree.name(of: $0.file) }), ["MotionChannel.swift"], "they live with the channel")
        XCTAssertTrue(
            declared.allSatisfy { $0.line.contains("target: Value") },
            "and take the value's own type: they are the state's, and no view's")
    }

    /// A CONTROL'S PURPOSE VALUE FROM A STATE IS CARRIED: `Slider($v)` hands the state to the host, which shows
    /// each new value and reports back what the user changes; the node describes no copy of it.
    func testAPurposeValueFromAStateIsCarried() {
        Renderer.shared.clearStates()
        let number = State(wrappedValue: 0.5)
        let flag = State(wrappedValue: true)
        let text = State(wrappedValue: "a")
        let due = State(wrappedValue: CalendarDate(year: 2026, month: 8, day: 2))
        let alarm = State(wrappedValue: ClockTime(hour: 9, minute: 30))
        let changed: [(Node, PropertyKey, String)] = [
            (Slider(number.projectedValue).node, RangeElementContract.value.token, "Slider"),
            (Stepper(number.projectedValue).node, RangeElementContract.value.token, "Stepper"),
            (Toggle(flag.projectedValue).kind(.switch).node, ToggleElementContract.isOn.token, "Toggle(switch)"),
            (Toggle(flag.projectedValue).kind(.checkbox).node, ToggleElementContract.isOn.token, "Toggle(checkbox)"),
            (TextField(text.projectedValue).node, TextElementContract.text.token, "TextField"),
            (TextEditor(text.projectedValue).node, TextElementContract.text.token, "TextEditor"),
            (SearchField(text.projectedValue).node, TextElementContract.text.token, "SearchField"),
            (DatePicker(due.projectedValue).node, DatePickerContract.date.token, "DatePicker"),
            (TimePicker(alarm.projectedValue).node, TimePickerContract.time.token, "TimePicker"),
        ]
        let shown: [(Node, PropertyKey, String)] = [
            (ProgressBar(number.projectedValue).node, ProgressBarContract.progress.token, "ProgressBar"),
            (Spinner(flag.projectedValue).node, SpinnerContract.isAnimating.token, "Spinner"),
        ]

        for (node, member, what) in changed + shown {
            XCTAssertNotNil(node.driven[member], "\(what) hands its state to the host")
            XCTAssertNil(node.properties[member], "\(what) describes no copy of it")
        }
        for (node, member, what) in changed {
            XCTAssertEqual(node.driven[member]?.direction, .inOut, "\(what): the user's change comes back")
        }
    }

    /// A STATE CARRIED BOTH WAYS IS WRITTEN THROUGH ITS TIE: a switch's tie writes the state as the program would -
    /// what an entry standing for it in a menu does with a choice - and a tie carrying a state one way writes nothing.
    func testOnlyAStateCarriedBothWaysIsWrittenThroughItsTie() throws {
        let flag = State(wrappedValue: false)
        let isOn = ToggleElementContract.isOn.token
        let isEnabled = EnabledElementContract.isEnabled.token
        let write = try XCTUnwrap(Toggle("Ruler", isOn: flag.projectedValue).node.driven[isOn]?.write)
        write(true.carried)
        XCTAssertTrue(flag.wrappedValue, "the state written through the switch's tie")
        write(.string("on"))
        XCTAssertTrue(flag.wrappedValue, "and nothing written by what stands for no value of its")
        XCTAssertNil(Button("Save").isEnabled(flag.projectedValue).node.driven[isEnabled]?.write, "one way: no writer")
    }

    /// A TOGGLE'S WORDS FROM A STATE CROSS AS A LABEL'S DO, through the text door one way, whichever way its value
    /// goes.
    func testAToggleCarriesItsWordsFromAState() throws {
        let caption = State(wrappedValue: "Sound")

        let page = try page(VStack {
            Toggle(caption.projectedValue, isOn: true).kind(.switch)
            Toggle(caption.projectedValue, isOn: false).kind(.checkbox)
        }.node)

        XCTAssertEqual(ties(page, .numbered(3), .numbered(4)), tied(["text"], to: 1, .out, .text, nil))
        XCTAssertEqual(ties(page, .numbered(3), .numbered(5)), tied(["text"], to: 1, .out, .text, nil))
        XCTAssertNil(page.at(.numbered(3), .numbered(4))?.properties["text"], "and no value beside it")
    }

    /// A PROPERTY CROSSING AS IT IS TAKES A STATE: a map's settings, a picker's range and form, a bar's look and an
    /// outline's color each drive the member they set from `$x`, with nothing built again for it.
    func testEveryPropertyCrossingAsItIsTakesAState() {
        let flag = State(wrappedValue: true)
        let number = State(wrappedValue: 8.0)
        let color = State(wrappedValue: Color.red)
        let day = State(wrappedValue: CalendarDate(year: 2026, month: 1, day: 1))
        let look = State(wrappedValue: BarButtonStyle.plain)
        let edge = State(wrappedValue: ScrollEdgeTreatment.hard)
        let split = SidebarView { Text("x") } detail: { Text("y") }
        let driven: [(Node, PropertyKey, String)] = [
            (Map().imagery(State(wrappedValue: MapImagery.satellite).projectedValue).node, MapContract.imagery.token, "imagery"),
            (Map().isScrollEnabled(flag.projectedValue).node, MapContract.isScrollEnabled.token, "isScrollEnabled"),
            (Map().isZoomEnabled(flag.projectedValue).node, MapContract.isZoomEnabled.token, "isZoomEnabled"),
            (Map().showsTraffic(flag.projectedValue).node, MapContract.showsTraffic.token, "showsTraffic"),
            (Map().showsUserLocation(flag.projectedValue).node, MapContract.showsUserLocation.token, "userLocation"),
            (DatePicker().minimum(day.projectedValue).node, DatePickerContract.minimum.token, "minimum"),
            (DatePicker().maximum(day.projectedValue).node, DatePickerContract.maximum.token, "maximum"),
            (DatePicker().format(State(wrappedValue: DateFormat.long).projectedValue).node,
             DatePickerContract.format.token, "DatePicker.format"),
            (TimePicker().format(State(wrappedValue: TimeFormat.medium).projectedValue).node,
             TimePickerContract.format.token, "TimePicker.format"),
            (Button("Go").stroke(color.projectedValue).node, BorderElementContract.stroke.token, "stroke"),
            (split.barForegroundColor(color.projectedValue).node, BarElementContract.barForegroundColor.token,
             "barForegroundColor"),
            (split.barGroupSpacing(number.projectedValue).node, BarElementContract.barGroupSpacing.token,
             "barGroupSpacing"),
            (split.barButtonStyle(look.projectedValue).node, BarElementContract.barButtonStyle.token, "barButtonStyle"),
            (split.barScrollEdge(edge.projectedValue).node, BarScrollEdgeElementContract.barScrollEdge.token, "barScrollEdge"),
            (Text("Page").bottomView(scrollEdge: edge.projectedValue) { Text("Foot") }.node.children
                .first { $0.type == BottomViewContract.nodeType } ?? Node(contract: BottomViewContract.self),
             BottomViewContract.scrollEdge.token, "bottomView's scrollEdge"),
        ]

        for (node, property, what) in driven {
            XCTAssertNotNil(node.driven[property], "\(what) drives its member")
            XCTAssertNil(node.properties[property], "\(what) is carried, not described")
        }
    }

    /// EACH EDGE ITS OWN STATE: a bar's edge and its page's bottom view's are two members on two nodes, each driven
    /// by the state handed to it - a write to one is not the other's.
    func testABarsEdgeAndABottomViewsEdgeAreTwoStates() throws {
        let barEdge = State(wrappedValue: ScrollEdgeTreatment.hard)
        let footEdge = State(wrappedValue: ScrollEdgeTreatment.hard)
        let page = Text("Page").bottomView(scrollEdge: footEdge.projectedValue) { Text("Foot") }
        let foot = try XCTUnwrap(page.node.children.first { $0.type == BottomViewContract.nodeType })
        let bar = SidebarView { Text("x") } detail: { Text("y") }.barScrollEdge(barEdge.projectedValue).node

        let ofBar = try XCTUnwrap(bar.driven[BarScrollEdgeElementContract.barScrollEdge.token])
        let ofFoot = try XCTUnwrap(foot.driven[BottomViewContract.scrollEdge.token])
        XCTAssertFalse(ofBar.state === ofFoot.state, "two states stand on two images")
        XCTAssertNil(foot.driven[BarScrollEdgeElementContract.barScrollEdge.token], "the foot holds no bar's edge")
        XCTAssertNil(bar.driven[BottomViewContract.scrollEdge.token], "the bar holds no foot's edge")

        let before = ofBar.current?()
        XCTAssertNotNil(before, "the bar's edge is read")
        XCTAssertEqual(before, ofFoot.current?(), "both hard")
        footEdge.wrappedValue = .none
        XCTAssertEqual(ofBar.current?(), before, "the foot's write leaves the bar's edge")
        XCTAssertNotEqual(ofFoot.current?(), before, "and moves the foot's own")
        barEdge.wrappedValue = .automatic
        XCTAssertNotEqual(ofBar.current?(), before, "the bar's write moves the bar's")
    }
}
