// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// One control at a time: what each one puts in the patch.
//
// The other tests here are about the MECHANISM - identity, memoization, handler
// ids - and controls appear in them only as material. This file is about the
// CONTRACT of each control: a modifier is written in Swift, a property crosses
// the host boundary, and nothing between the two says they agree on the name.
//
// That gap is silent by design. An unknown property is ignored rather than
// reported, so a modifier a host has not caught up with does nothing at
// all, looks exactly like one that works, and no test that exercises the
// mechanism will ever notice.
//
// So every control is built here with every modifier it declares. Four tests
// keep the set honest:
//
//   testEveryControlCarriesOnlyWhatItsContractDeclares   no name a host would guess at
//   testEveryModifierIsExercised    a modifier missing from a case fails HERE
//   testEveryControlHasACase        a new control with no case fails HERE
//   testTheSharedTierIsCoveredOnce  the protocol tiers, on one tree
//
// The tier modifiers - padding, margin, font, horizontalAlignment - are
// deliberately NOT repeated per control. They live on protocols and are applied
// by one shared host path, so covering them once per control would prove one
// rule two dozen times. That is what the protocol tiers are for; the `Elements`
// case covers them once, on a stack holding a label.

import Foundation
import XCTest
@_spi(Host) @testable import StateUI

extension StyleKey where Target == Stack {
    fileprivate static let card = StyleKey("Card")
}

/// One control, built with everything of its own that it can do.
@MainActor
private struct ControlCase {
    /// The StateUI node type, which is also what the case is called.
    let name: String

    /// The files under Views/ whose modifiers this case has to exercise.
    let sources: [String]

    let node: Node

    init(_ name: String, source: String, _ element: any Element) {
        self.init(name, sources: [source], element)
    }

    init(_ name: String, sources: [String], _ element: any Element) {
        self.name = name
        self.sources = sources
        self.node = element.node
    }
}

@MainActor
final class ControlTests: XCTestCase {
    /// A turn, a sizing, a lean and a move, STATED rather than computed: a
    /// chain like `.rotate(15).scaleX(1.5).skew(10, 5)` puts a libm result in
    /// the patch, and the host's maths library is not part of this library's
    /// contract. The six numbers are binary fractions, which every platform
    /// holds to the bit, and they are still a SHEAR - the two axes are not at a
    /// right angle - which is the part only a geometry can draw. What the chain
    /// itself works out is asserted in MotionTests.
    private static var leaned: ViewTransform {
        var transform = ViewTransform.identity
        transform.a = 1.5
        transform.b = 0.375
        transform.c = -0.25
        transform.d = 0.9375
        transform.tx = 6
        transform.ty = 7
        return transform
    }

    /// Built on demand rather than stored: a Node holds the closures its events
    /// run, so the list is not Sendable and cannot be a static `let` under
    /// Swift 6 - the same rule that decided where the library keeps its state.
    private static var cases: [ControlCase] {
        // The numbering starts over, so a case says the same numbers whichever
        // test read this first: a state number is issued from a counter the
        // whole process shares. See Renderer+Cycle.swift.
        Renderer.shared.clearStates()

        // A binding needs somewhere to live; a State is a reference, so this is
        // the same thing an application holds.
        let offset = State(wrappedValue: Point.zero)
        let refreshing = State(false)
        let hasBack = State(false)
        let hasForward = State(false)
        let placed = State(wrappedValue: Rect(x: 0, y: 0, width: 0, height: 0))
        let drawn = State(wrappedValue: Rect(x: 0, y: 0, width: 0, height: 0))
        let selected = State<String?>(wrappedValue: "two")
        let turn = State(wrappedValue: 0.0)
        let dial = State(wrappedValue: ControlDial())
        let carry = LocalDrag<Int>()
        return [
            ControlCase("Text", source: "Text.swift",
                Text("Total")
                    .lineBreak(.tailTruncation)
                    .lineHeight(1.5)
                    .maximumLines(2)
                    .textAlignment(horizontal: .center, vertical: .bottom)
                    .isSelectable(true)
                    .textDecorations([.underline, .strikethrough])),

            // A text of runs: a TextSpan is not a view, so it has no case of
            // its own, and Text.swift is the file that declares it.
            ControlCase("Text", source: "Text.swift",
                Text {
                    TextSpan("let ")
                        .textColor(.purple)
                        .background(.whiteSmoke)
                        .font(.family("Menlo").size(13).weight(.bold))
                        .isFontAutoScalingEnabled(false)
                        .letterSpacing(0.5)
                        .textDecorations(.underline)

                    TextSpan("counter").textColor(.steelBlue)
                }),

            // A menu on a page is the button opening it: its own members are said here.
            ControlCase("Menu", source: "Menu.swift",
                Menu { Button("By name") } label: { Label("Sort", icon: "sort.png").iconSide(.end).iconSize(18).iconSpacing(6) }
                    .showsMenuArrow(false)
                    .style(StyleKey<Button>("panelMenu"))),

            ControlCase("Button", source: "Button.swift",
                Button {} label: { Label("Increment", icon: "tab_list.png").iconSide(.start).iconSpacing(8) }
                    .stroke(.gray)
                    .lineWidth(1)
                    .shape(.roundedRectangle(8))
                    .lineBreak(.noWrap)
                    .keyboardShortcut("i", modifiers: [.primary, .shift])
                    .role(.primary)
                    .onPressed {}
                    .onReleased {}),

            ControlCase("MenuButton", source: "Button.swift",
                Button("Save") {}
                    .contextMenu { Button("Save as") }
                    .showsMenuArrow(false)),

            ControlCase("IconButton", source: "Button.swift",
                Button {} label: { Label("List", icon: "tab_list.png").iconSize(14) }
                    .shows(.iconOnly)
                    .contentMode(.fit)),

            ControlCase("TextField", source: "TextField.swift",
                TextField("Ada")
                    .isPassword(false)
                    .submitLabel(.done)
                    .showsClearButton(true)
                    .onTextChanged { _ in }
                    .onSelectionChanged { _ in }
                    .onSubmitted {}
                    .onKeyPressed([.upArrow]) { _ in }),

            ControlCase("TextEditor", source: "TextEditor.swift",
                TextEditor("Notes")
                    .growsWithText(true)
                    .onTextChanged { _ in }
                    .onSelectionChanged { _ in }),

            ControlCase("Image", source: "Image.swift",
                Image("tab_list.png")
                    .contentMode(.fill)
                    .isAnimating(true)),


            ControlCase("Picker", source: "Picker.swift",
                Picker(["Small", "Medium", "Large"], selection: State(wrappedValue: "Medium").projectedValue) {
                    Label($0, icon: .home).iconSide(.end)
                }
                    .placeholder("Size")
                    .kind(.segmented)
                    .tint(.gray)
                    .isOpen(false)
                    .onOpened {}
                    .onClosed {}),

            ControlCase("DatePicker", source: "DatePicker.swift",
                DatePicker(LocalDate(year: 2026, month: 8, day: 2))
                    .date(LocalDate(year: 2026, month: 8, day: 9))
                    .minimum(LocalDate(year: 2026, month: 1, day: 1))
                    .maximum(LocalDate(year: 2026, month: 12, day: 31))
                    .format(.long)
                    .isOpen(false)
                    .onDateChanged { _ in }
                    .onOpened {}
                    .onClosed {}),

            ControlCase("TimePicker", source: "TimePicker.swift",
                TimePicker(LocalTime(hour: 9, minute: 30))
                    .time(LocalTime(hour: 21, minute: 5, second: 30))
                    .format(.short)
                    .isOpen(false)
                    .onTimeChanged { _ in }
                    .onOpened {}
                    .onClosed {}),


            ControlCase("Toggle", source: "Toggle.swift",
                Toggle(isOn: true) { Label("Agree", icon: "ruler.png") }
                    .kind(.checkbox)
                    .textCase(.uppercase)
                    .tint(.firebrick)
                    .onToggled { _ in }),


            ControlCase("ColorPicker", source: "ColorPicker.swift",
                ColorPicker(.steelBlue)
                    .color(.firebrick)
                    .choosesOpacity(true)
                    .onColorChanged { _ in }),

            ControlCase("Link", source: "Link.swift",
                Link("Terms", address: "https://www.swift.org/legal")
                    .text("Terms of use")
                    .textCase(.uppercase)
                    .textColor(.firebrick)
                    .onClicked {}),

            ControlCase("Slider", source: "Slider.swift",
                Slider(40)
                    .minimum(0)
                    .maximum(100)
                    .tint(.cornflowerBlue)
                    .onValueChanged { _ in }
                    .onPressed {}
                    .onReleased {}),

            ControlCase("Stepper", source: "Stepper.swift",
                Stepper(4)
                    .value(4)
                    .minimum(1)
                    .maximum(12)
                    .step(2)
                    .onValueChanged { _ in }),

            ControlCase("SearchField", source: "SearchField.swift",
                SearchField("al")
                    .submitLabel(.search)
                    .onTextChanged { _ in }
                    .onSelectionChanged { _ in }
                    .onSubmitted {}),

            ControlCase("Spinner", source: "Spinner.swift",
                Spinner(true)
                    .tint(.cornflowerBlue)),

            ControlCase("ProgressBar", source: "ProgressBar.swift",
                ProgressBar(0.4)
                    .progress(0.4)
                    .tint(.cornflowerBlue)),

            // A spacer: room that pushes, at least 8 long, here drawn as a blur in a capsule.
            ControlCase("Spacer", source: "Spacer.swift",
                Spacer()
                    .preferredWidth(24)
                    .preferredHeight(12)
                    .minimumWidth(8)
                    .background(.blur(.thin))
                    .shape(.capsule)),

            // A surface: the room it is offered made of its material, here a blur, in its box's shape and outlined.
            ControlCase("Surface", source: "Surface.swift",
                Surface(.blur(.regular))
                    .shape(.capsule)
                    .stroke(.white)
                    .lineWidth(1)),

            ControlCase("Separator", source: "Separator.swift", Separator()),
            ControlCase("Toolbar", source: "Toolbar.swift",
                Toolbar {
                    Button("Bold") {}.placement(at: .start)
                    Toggle("Lock", isOn: State(false).projectedValue)
                    Button("Clear") {}.placement(at: .overflow)
                }
                .barBackground(.color(.navy))
                .barForegroundColor(.white)
                .barItemLook(.plain)
                .barGroupSpacing(12)),
            ControlCase("SplitView", source: "SplitView.swift",
                SplitView(.horizontal) { Text("One").splitLength(.automatic); Text("Two") }
                    .dividerThickness(8)
                    .setValue(SplitViewContract.adjustments, [SplitAdjustment(orientation: .horizontal, sizes: [], slackWeight: 1)])
                    .divider { _ in Capsule().fill(Color.gray) }),
            ControlCase("SplitDivider", source: "SplitDivider.swift",
                SplitDivider(after: .named("one"), direction: .vertical, thickness: 8,
                             drivenThickness: nil, appearance: nil).body),

            ControlCase("Grid", source: "Grid.swift",
                Grid {
                    Text("Top left")

                    Text("Spanning both")
                        .gridRow(1)
                        .gridColumnSpan(2)
                }
                .rows(.fixed(70), .automatic)
                .columns(.fill, .proportional(2))
                .rowSpacing(12)
                .columnSpacing(8)),

            ControlCase("Stack", source: "Stack.swift",
                Stack(.horizontal) {
                    Text("One")
                }
                .spacing(6)
                .wraps(true)
                .lineSpacing(4)
                .lineAlignment(.center)),

            ControlCase("ZStack", source: "ZStack.swift",
                ZStack {
                    Rectangle()
                        .fill(.cornflowerBlue)
                        .dragValue(1, in: carry)
                        .area(.proportional(Rect(x: 0, y: 0, width: 1, height: 0.5)))

                    Text("Bottom right")
                        .alignment(horizontal: .end, vertical: .bottom)
                }
                .onLocalDrop(in: carry, proposing: { _ in 1 }, preview: State<Int?>(wrappedValue: nil).projectedValue) {
                    _ in
                }
                .stroke(.lightGray)
                .lineWidth(1)
                .shape(.roundedRectangle(12))
                .clipsContent(true)),

            ControlCase("SafeAreaInset", source: "View+SafeAreaInset.swift",
                Text("Messages").safeAreaInset(edge: .bottom) { Text("At the foot") }),

            ControlCase("ScrollView", source: "ScrollView.swift",
                ScrollView {
                    Text("content")
                }
                .scrollEdge(.hard, at: .top)
                .orientations(.all)
                .scrollIndicator(horizontal: .visible, vertical: .never)
                // The offset is ONE POINT - both axes on one state - written
                // by the host on its own frames and animated by it on a write.
                .scrollOffset(offset.projectedValue)
                .onScrollStopped {}
                // The pull: offered, its spinner on a state the pull writes into.
                .isRefreshEnabled(true)
                .isRefreshing(refreshing.projectedValue)
                .onRefreshRequested {}),

            // The collection as its view writes it: every entry's identity, the
            // layout, the selection, and what selecting, opening and scrolling to
            // the end raise. A composed view, so the case is its body built.
            ControlCase("ItemsView", source: "ItemsView.swift",
                ItemsView(["one", "two"]) { Text($0) }
                    .header { Text("Words") }
                    .layout(.grid(minimumItemWidth: 120, spacing: 8))
                    .selection(selected.projectedValue)
                    .onItemActivated { _ in }
                    .onEndReached(within: 5) {}
                    .isRefreshEnabled(true)
                    .isRefreshing(refreshing.projectedValue)
                    .onRefreshRequested {}
                    .node.built),

            // The custom layout as its view writes it: the views, the arithmetic, the
            // phase and the hand over them. A composed view, so the case is its body built.
            ControlCase("Layout", sources: ["PlacedStack.swift", "Layout.swift"],
                Layout(["one", "two"], parameters: turn.projectedValue) {
                    Text($0)
                        .layoutBody(.followsLayout(response: .milliseconds(420), damping: 0.6))
                } placements: { context, phase in
                    [Placement(Rect(x: phase, y: 0, width: context.bounds.width / 2, height: context.bounds.height)), Placement(Rect(x: context.bounds.width / 2, y: 0, width: 10, height: 10))]
                }
                .interaction(
                    .value(turn.projectedValue, gesture: .translation(.horizontal, unit: .points(90))).reversed(true).range(0...1).snaps(.every(1))
                        .release(.projected(.eased(.milliseconds(400)))))
                .following(selected.projectedValue)
                .shade {
                    Rectangle()
                        .fill(.black)
                }
                .layoutBodies(.onChange())
                .mirrorsRightToLeft(true)
                .onItemActivated { _ in }
                .onItemDragUpdated { _ in }
                .onItemDismissed { _ in }
                .motionLaw(.spring(response: .milliseconds(240)), for: turn.projectedValue)
                .node.built),

            // A pan and two fingers over the custom layout: a rotation and a magnification, each driving its axis.
            ControlCase("Layout", sources: ["PlacedStack.swift", "Layout.swift"],
                Layout(["one", "two"], parameters: dial.projectedValue) { Text($0) } placements: { context, dial in
                    [Placement(Rect(x: dial.turn, y: 0, width: context.bounds.width / 2 * dial.size, height: context.bounds.height)), Placement(.zero)]
                }
                .interaction(
                    .simultaneous([
                        Interaction.value(dial.projectedValue.turn, gesture: .rotation(degreesPerUnit: 90)).range(0...1).snaps(.endpoints),
                        Interaction.value(dial.projectedValue.size, gesture: .magnification).range(1...2).snaps(.endpoints),
                        Interaction.value(dial.projectedValue.x, gesture: .translation(.horizontal, unit: .points(90))).reversed(true).range(0...1).snaps(.endpoints),
                        Interaction.value(dial.projectedValue.y, gesture: .translation(.vertical, unit: .points(90))).reversed(true).range(0...1).snaps(.endpoints),
                    ])
                        .release(.projected(.eased(.milliseconds(400)))))
                .node.built),

            // Both halves of a map: the control, and the markers on it. A Marker is
            // not a control of its own - it is a marker on the map - so this
            // case is where its modifiers are exercised as well. Where the
            // map LOOKS is an act (moveToRegion), checked with the other acts
            // in HostActCallShapeTests rather than here.
            ControlCase("Map", source: "Map.swift",
                Map(region: MapRegion(center: MapLocation(latitude: 52.2297, longitude: 21.0122), radiusMeters: 3000))
                    .imagery(.hybrid)
                    .isScrollEnabled(true)
                    .isZoomEnabled(true)
                    .showsTraffic(false)
                    .showsUserLocation(false)
                    .markers {
                        MapMarker("Royal Castle", at: MapLocation(latitude: 52.2479, longitude: 21.0155))
                            .subtitle("Plac Zamkowy 4")
                            .role(.place)
                            .onSelected {}
                            .onDetailsClicked {}

                        MapMarker("Lazienki Park", at: MapLocation(latitude: 52.2151, longitude: 21.0355))
                    }
                    .onLocationClicked { _ in }),

            // The case's source is the URL form; HTML written in place
            // travels as a list under the same name - the brush rule, one
            // level up. The canGoBack and canGoForward bindings are written by
            // their events.
            ControlCase("WebView", source: "WebView.swift",
                WebView("https://example.com/docs")
                    .userAgent("StateUI/1.0")
                    .canGoBack(into: hasBack.projectedValue)
                    .canGoForward(into: hasForward.projectedValue)
                    .onNavigating { _ in }
                    .onNavigated { _ in }
                    .onProcessTerminated {}),

            // The shapes. What they share is the Shape tier, covered once by the
            // Elements case below; each of these carries only its own.
            ControlCase("Rectangle", source: "Rectangle.swift",
                Rectangle()
                    .cornerRadius(topStart: 16, topEnd: 16, bottomStart: 0, bottomEnd: 0)),

            ControlCase("Ellipse", source: "Ellipse.swift", Ellipse()),

            ControlCase("Capsule", source: "Capsule.swift", Capsule()),

            ControlCase("Line", source: "Line.swift",
                Line(from: Point(x: 0, y: 0), to: Point(x: 240, y: 40))),

            ControlCase("Path", source: "Path.swift",
                Path(PathGeometry(from: .zero))
                    .geometry(PathGeometry(from: .zero) { $0.line(to: Point(x: 20, y: 40)) })
                    // The one transform, sent as its whole matrix: a matrix
                    // with a lean in it exercises the part only a geometry
                    // can draw.
                    .geometryTransform(Self.leaned)),

            ControlCase("Polygon", source: "Polygon.swift",
                Polygon([Point(x: 20, y: 0), Point(x: 40, y: 40), Point(x: 0, y: 40)])
                    .points([Point(x: 20, y: 0), Point(x: 40, y: 40), Point(x: 0, y: 40)])
                    .fillRule(.nonzero)),

            ControlCase("Polyline", source: "Polyline.swift",
                Polyline([Point(x: 0, y: 30), Point(x: 20, y: 5), Point(x: 40, y: 25)])
                    .points([Point(x: 0, y: 30), Point(x: 20, y: 5), Point(x: 40, y: 25)])
                    .fillRule(.evenOdd)),

            // A canvas, and the instructions it draws - every one of them, since
            // the format they travel in is read in one place by a host.
            ControlCase("Canvas", source: "Canvas+Drawing.swift",
                Canvas(value: 2.0) { _, value in Draw.lineWidth(value) }),
            ControlCase("Canvas", source: "Canvas.swift",
                Canvas {
                    Draw.fillColor(.cornflowerBlue)
                    Draw.strokeColor(Color(light: .black, dark: .white))
                    Draw.lineWidth(2)
                    Draw.textColor(.white)
                    Draw.fontSize(14)
                    Draw.opacity(0.9)

                    Draw.strokeLine(x1: 0, y1: 0, x2: 40, y2: 40)
                    Draw.strokeRectangle(x: 0, y: 0, width: 20, height: 10)
                    Draw.strokeRoundedRectangle(x: 0, y: 0, width: 20, height: 10, cornerRadius: 4)
                    Draw.strokeEllipse(x: 0, y: 0, width: 20, height: 20)
                    Draw.strokeArc(
                        x: 0, y: 0, width: 20, height: 20,
                        startAngle: 0, endAngle: 90, clockwise: true, closed: false)
                    Draw.strokePath(PathGeometry(from: .zero) { $0.line(to: Point(x: 10, y: 10)) })

                    Draw.fillRectangle(x: 0, y: 0, width: 20, height: 10)
                    Draw.fillRoundedRectangle(x: 0, y: 0, width: 20, height: 10, cornerRadius: 4)
                    Draw.fillEllipse(x: 0, y: 0, width: 20, height: 20)
                    Draw.fillArc(
                        x: 0, y: 0, width: 20, height: 20,
                        startAngle: 0, endAngle: 90, clockwise: true)
                    Draw.fillPath(PathGeometry(from: .zero) { $0.line(to: Point(x: 10, y: 10)) })

                    // A comma in the text: the string carries its own length,
                    // so it is text and never a separator.
                    Draw.text(
                        "Hello, world", x: 10, y: 20, width: 80, height: 16,
                        horizontalAlignment: .center, verticalAlignment: .bottom)

                    Draw.saveGraphics()
                    Draw.translate(4, 4)
                    Draw.rotate(45)
                    Draw.scale(2)
                    Draw.restoreGraphics()
                }),

            // The protocol tiers, once, on the four controls it takes to reach all
            // of them: a stack for spacing and padding, a label for text, font and
            // alignment, a shape for what a shape is drawn with, and a field for
            // input. The grid placement is on the label because that is where a
            // placement lives - on the child, not the grid.
            ControlCase("Elements", sources: SourceTree.sharedTier,
                VStack {
                    // The Shape tiers, which the shapes share - so they are
                    // checked here rather than in each of their cases, exactly
                    // as the font tier is.
                    Rectangle()
                        .fill(.radialGradient([
                            GradientStop(.white, 0),
                            GradientStop(.steelBlue, 1),
                        ], center: Point(x: 0.3, y: 0.3), radius: 0.8))
                        .stroke(.linearGradient([
                            GradientStop(.gold, 0),
                            GradientStop(.tomato, 1),
                        ], from: Point(x: 0, y: 0), to: Point(x: 1, y: 1)))
                        .lineWidth(2)
                        .dash([4, 2])
                        .dashPhase(1)
                        .lineCap(.round)
                        .lineJoin(.bevel)
                        .miterLimit(4)
                        .contentMode(.fill)
                        // The one transform, on the geometry: a matrix with a
                        // lean in it exercises the part only a geometry draws.
                        .geometryTransform(Self.leaned)
                        // An id written by hand: who it is - and a transition id,
                        // what its presentation is shared by on its page.
                        .id("sample")
                        .transitionID("sample")
                        // A gradient behind a view, which is what a Brush is for
                        // everywhere else.
                        .background(Color(light: .whiteSmoke, dark: .black))

                    Text("Tiers")
                        .textColor(.firebrick)
                        .letterSpacing(1.5)
                        .textCase(.uppercase)
                        .font(.subtitle.family("OpenSansRegular").size(20).weight(.bold))
                        .isFontAutoScalingEnabled(false)
                        .textAlignment(horizontal: .center)
                        // What the view says about itself: a handle for a
                        // driver, and what a screen reader says and does.
                        .accessibilityIdentifier("tiers")
                        .accessibilityLabel("The shared tier")
                        .accessibilityHint("Everything every view can be told")
                        .accessibilityRole(.adjustable)
                        .accessibilityValue("3 of 5")
                        .tooltip("Every view can say what it does")
                        .accessibilityHeading(.h2)
                        .accessibilityPresence(.element)
                        .gridRow(1)
                        .gridColumn(2)
                        .gridRowSpan(3)
                        .gridColumnSpan(4)
                        // The other layout that asks a child where it goes.
                        // Harmless on a view in none: an area means something
                        // only to the layout that asks for it.
                        .area(.absolute(Rect(x: 0, y: 0, width: 120, height: 40)))
                        .padding(horizontal: 8, vertical: 4)

                    // The input tier, which TextField, TextEditor and SearchField all
                    // share - checked here rather than in each of their cases,
                    // exactly as the shape tier is.
                    TextField("Ada")
                        .placeholder("Name")
                        .placeholderColor(.lightGray)
                        .isReadOnly(false)
                        .inputPurpose(.email)
                        .maximumLength(40)
                        .isSpellCheckEnabled(false)
                        .isTextPredictionEnabled(false)
                        .selection(TextSelection(start: 1, count: 2))
                }
                .spacing(12)
                .wraps(true)
                .lineSpacing(4)
                .lineAlignment(.center)
                // The safe area is one of the LAYOUT tier's own properties;
                // a set of edges spells its bits in the patch.
                .ignoresSafeArea([.start, .top])
                .clipsContent(true)
                .letsInputThrough(true)
                // How its children come onto their places is the layout tier's too.
                .layoutBodies(.onChange(response: .milliseconds(320), damping: 0.8))
                .style(.card)
                .padding(start: 24, top: 16, end: 24, bottom: 16)
                .margin(start: 4, top: 8, end: 4, bottom: 8)
                .alignment(horizontal: .center, vertical: .fill)
                .isVisible(true)
                .isEnabled(false)
                .ignoresInput(false)
                .layoutDirection(.rightToLeft)
                .opacity(0.5)
                .background(.whiteSmoke)
                .width(200)
                .height(100)
                .minimumWidth(50)
                .minimumHeight(25)
                .maximumWidth(400)
                .maximumHeight(300)
                .rotation(15)
                .rotationX(30)
                .rotationY(45)
                .scale(1.5)
                .scaleX(2)
                .scaleY(3)
                .translationX(10)
                .translationY(20)
                .pivotX(0.25)
                .pivotY(0.75)
                .zIndex(3)
                // Where the layout puts the view and where it is drawn: a reading by key each.
                .samples(\.layoutFrame, into: placed.projectedValue)
                .samples(\.presentationFrame, into: drawn.projectedValue)
                // Every gesture StateUI has, on one view - which is legal, and the
                // only way to check that each recognizer is asked for on its
                // own terms.
                .onTapped(count: 2) {}
                .takesOneTapPerRun()
                .onLongPressed(minimum: .milliseconds(800)) {}
                .onSwiped(directions: [.left, .up], threshold: 60) { _ in }
                .onPanUpdated(touchCount: 1) { _ in }
                .onPinchUpdated { _ in }
                .onRotationUpdated { _ in }
                .onPointerEntered {}
                .onPointerExited {}
                .onPointerMoved { _ in }
                .onPointerPressed { _ in }
                .onPointerReleased { _ in }
                .dragText("Alpha")
                .isDraggable(true)
                .onDragStarting {}
                .onDragEnded {}
                .onDropped { _ in }
                .onDropped(files: [FileType("Text", extensions: ["txt"])]) { _ in }
                .onDragEntered {}
                .onDragExited {}),
        ]
    }

    // MARK: - What a host is handed

    /// EVERY CONTROL CARRIES ONLY WHAT ITS CONTRACT DECLARES: every case,
    /// rendered from nothing, puts on each element of its patch properties,
    /// registrations, transitions and handlers its element's contract - its
    /// own members and its tiers' - declares, and nothing a host would have to
    /// guess at.
    /// A menu written again stands in for the last, all of it: a button's kind of menu, and a view's context menu.
    func testAMenuWrittenAgainStandsInForTheLast() {
        let button = Button("Share").contextMenu { Button("Mail") }.menu { Button("Message") }.node
        XCTAssertNil(button.properties[ButtonMenuElementContract.menuOpening.token],
                     "the second menu says no opening, so none stands")

        let text = Text("Row").contextMenu { Button("Copy") }.contextMenu { Button("Paste") }.node
        XCTAssertEqual(text.children.filter { $0.type == ContextMenuContract.nodeType }.count, 1)
    }

    /// The later `isOpen` wins whole, a state's or a value's: the state before it is no longer written, and what hears
    /// the control open hears it wherever it was written.
    func testOnlyTheLastIsOpenIsWritten() throws {
        let first = State(wrappedValue: false)
        let last = State(wrappedValue: false)
        var heard = 0
        let picker = Picker(["Small", "Large"], selection: State(wrappedValue: "Small").projectedValue)
            .onOpened { heard += 1 }
            .isOpen(first.projectedValue)

        for (node, wins) in [(picker.isOpen(last.projectedValue).node, true), (picker.isOpen(false).node, false)] {
            last.wrappedValue = false
            let renders = Renders()
            let patch = renders.settled(node)
            XCTAssertTrue(renders.fire(try XCTUnwrap(patch.events?["opened"])))

            XCTAssertFalse(first.wrappedValue, "the superseded state was written")
            XCTAssertEqual(last.wrappedValue, wins)
        }
        XCTAssertEqual(heard, 2)
    }

    /// A picker of a moment given a day or a time of its own later no longer asks the moment: one that takes no choice
    /// refuses none of the later state's.
    func testAMomentWrittenOverRefusesNoChoice() throws {
        let beyond = State(wrappedValue: Date(timeIntervalSince1970: 1e18))
        let day = State(wrappedValue: LocalDate(year: 2026, month: 10, day: 18))
        let time = State(wrappedValue: LocalTime(hour: 9, minute: 30))
        var heard: [String] = []

        let date = DatePicker(beyond.projectedValue).date(day.projectedValue).onDateChanged { _ in heard.append("date") }
        let clock = TimePicker(beyond.projectedValue).time(time.projectedValue).onTimeChanged { _ in heard.append("time") }
        for (node, event, chosen) in [
            (date.node, EventKey.dateChanged, LocalDate(year: 2026, month: 10, day: 19).memberValue),
            (clock.node, .timeChanged, LocalTime(hour: 10, minute: 0).memberValue),
        ] {
            let renders = Renders()
            let patch = renders.settled(node)
            XCTAssertTrue(renders.fire(try XCTUnwrap(patch.events?[event]), with: [chosen]))
        }

        XCTAssertEqual(heard, ["date", "time"])
    }

    /// A picker opened by a state is closed by the user into that state: `isOpen($x)` goes both ways.
    func testAPickerClosedByTheUserWritesItsState() {
        let showing = State(wrappedValue: true)
        let day = State(wrappedValue: LocalDate(year: 2026, month: 10, day: 18))
        let renders = Renders()

        let patch = renders.render(DatePicker(day.projectedValue).isOpen(showing.projectedValue).node)
        renders.fire(patch.events?["closed"] ?? -1)

        XCTAssertFalse(showing.wrappedValue, "the user's close came back")
    }

    /// A button can say it has no role of its own: `.normal` takes the main action's role off it in one spelling,
    /// with no `if` around the modifier to change what the button is.
    func testAButtonSaysItHasNoRole() {
        let renders = Renders()

        let first = renders.render(Button("Save").role(.primary).id("save").node)
        let then = renders.render(Button("Save").role(.normal).id("save").node)

        XCTAssertEqual(first.properties["Button.role"], ButtonRole.primary.memberValue)
        XCTAssertEqual(
            then.properties["Button.role"], ButtonRole.normal.memberValue, "the same button, its role changed")
        XCTAssertFalse(then.replace, "no new button")
    }

    /// A text of runs keeps a menu written on it beside its runs.
    func testATextOfRunsKeepsAMenuWrittenOnIt() {
        let node = Text { TextSpan("let ") }.contextMenu { Button("Copy") }.node

        XCTAssertEqual(node.children.map(\.type), [TextSpansContract.nodeType, ContextMenuContract.nodeType])
    }

    func testEveryControlCarriesOnlyWhatItsContractDeclares() throws {
        var checked = 0

        for control in Self.cases {
            let patch = Differ().reconcile(nil, with: control.node).patch

            for element in patch.subtree {
                guard let contract = LibraryContracts.elements.first(where: { $0.nodeType == element.type }) else {
                    XCTFail("\(control.name): \(element.type.name) has no contract")
                    continue
                }

                let carried = Set(element.properties.keys.map(\.name))
                    .union(element.cleared.map(\.name))
                    .union(element.driven?.attachments.keys.map(\.name) ?? [])
                    .union(element.describedMotions.keys.map(\.name))
                    .union(element.eventNames.map(\.name))

                XCTAssertEqual(
                    carried.subtracting(Self.names(wornBy: contract)).sorted(), [],
                    "\(control.name): \(element.type.name) carries what its contract does not declare")
                checked += 1
            }
        }

        XCTAssertGreaterThan(checked, 45, "the cases rendered almost nothing")
    }

    /// Every member name a contract lets its element carry: its own, and its
    /// tiers' with theirs.
    private static func names(wornBy contract: any Contract.Type) -> Set<String> {
        Set(contract.worn.flatMap { $0.members }.compactMap(keyName(of:)))
    }


    // MARK: - The set, kept honest

    /// A modifier that no case uses is a modifier no patch here carries, which
    /// is a modifier a host can quietly not implement.
    func testEveryModifierIsExercised() throws {
        var covered: [String: Set<String>] = [:]

        for control in Self.cases {
            for source in control.sources {
                covered[source, default: []].formUnion(Self.propertyKeys(in: control.node))
            }
        }

        var read = 0

        for (source, keys) in covered.sorted(by: { $0.key < $1.key }) {
            let declared = try SourceTree.propertyKeys(in: source)
            let missing = declared.subtracting(keys).sorted()

            read += declared.count

            XCTAssertTrue(missing.isEmpty, """
                \(source) declares \(missing.joined(separator: ", ")), which no \
                case in this file uses.

                A property no case carries is one a host can leave out \
                without anything failing. Add the modifier to the case for that \
                control.
                """)
        }

        XCTAssertGreaterThan(read, 110, "the scan read almost nothing")
    }

    /// The same promise for a file that has no case OF ITS OWN - a tier.
    ///
    /// The guard above groups by SOURCE FILE and then walks the files that have
    /// cases, so a file with none was never asked about at all. A tier file
    /// has no case of its own, so its modifiers are nobody's to prove unless
    /// this asks.
    ///
    /// A tier belongs to several controls, so the question it can answer is
    /// weaker and is the one the other guard's own message asks: is this
    /// property carried by SOME case, or built by some test? Proof is taken
    /// from wherever it comes, exactly as `testEveryEventModifierIsExercised`
    /// takes it. A `ToolbarButton` is the case for the second: it is not a view,
    /// so it has no case here, and PageTests is where it is built with
    /// everything it can do.
    func testEveryModifierOfATierIsExercisedSomewhere() throws {
        let withCases = Set(Self.cases.flatMap(\.sources))
        let rendered = Self.cases.reduce(into: Set<String>()) { $0.formUnion(Self.carriedNames(in: $1.node)) }
        let tests = try SourceTree.testSources().map(\.text).joined(separator: "\n")
        var missing: [String] = []
        var read = 0

        for source in try SourceTree.controlSources() where !withCases.contains(source) {
            let declared = try SourceTree.propertyKeys(in: source)

            read += declared.count

            // A test writes `.lineWidth(`, or reads what a message carried,
            // `properties["side"]`; the anchors keep `text` from being answered by
            // `textColor`.
            for key in declared.sorted()
            where !rendered.contains(key) && !tests.contains(".\(key)(") && !tests.contains("[\"\(key)\"]") {
                missing.append("\(source) declares \(key)")
            }
        }

        XCTAssertGreaterThan(read, 22, "the scan read almost nothing")
        XCTAssertEqual(missing, [], """
            These are declared by a file with no case of its own, and no \
            case carries them:

            \(missing.joined(separator: "\n"))

            A tier is shared, so it has no case of its own - but a property no \
            case carries is still one the renderer can leave out without \
            anything failing. Add the modifier to the case of a control that \
            conforms to the tier.
            """)
    }

    /// EVERY PROPERTY CAN BE HANDED A BINDING: for every value modifier -
    /// `opacity(_ value: Double)`, `isVisible(_ value: Bool)`,
    /// `alignment(horizontal: HorizontalAlignment)` - there is a twin taking
    /// `Binding<T>`, so a property whose value is decided somewhere else is
    /// never a reason to build the view again. Each twin stands beside its
    /// value form, and this is what keeps the two together: a value modifier
    /// added without its twin is named here.
    ///
    /// WHAT IS ALLOWED OUT is named one by one, and each for a reason the host
    /// gives: a value it cannot be handed whole (a brush, a picture, a
    /// shape, a transform, a law, a run of numbers), a NAME rather than a
    /// value (a style key, a radio group), a rectangle - four
    /// lanes where a plain value is one - the tiers no view wears: a bar's
    /// item, a run of text, a map's marker - a button's role, said where it
    /// is written - and a value that makes its element anew, which a state
    /// the host carries past the tree cannot. A BUNDLE of members - a font - is handed whole only as a value: its
    /// twins are the labeled forms beside it, one for each member a state drives.
    func testEveryValueModifierHasABindingTwin() throws {
        // A key is its owner's, as the modifier's file is: `Picker.kind` remakes a picker and spares no other `kind`.
        let remaking = Set(LibraryContracts.remaking.map(\.name))
        let allowed: Set<String> = Set([
            // A button's purpose in its window, said where it is written.
            "role",
            // Named rather than valued.
            "style", "source", "userAgent", "content",
            // A value the host cannot be handed whole - a gradient among them.
            "icon", "pageIcon", "dash", "points", "options", "columns", "rows",
            "shape", "geometry", "geometryTransform", "transform", "motionLaw", "release", "interaction", "layoutBody",
            "layoutBodies", "transition",
            "id", "assign", "area",
            // Tiers no view wears: a bar's item, a run of text, a map's marker - and an entry's automation name,
            // whose twin a view's tier carries.
            "title", "ignoresSafeArea", "accessibilityIdentifier",
            // A request the host reads with the list's frames, as it reads `onVisibleItemsChanged`: no member it
            // carries, so no state reaches it.
            "preservesScrollPosition",
        ])
        var values: Set<String> = []
        var twins: Set<String> = []

        for (path, text) in try SourceTree.allSources() where path.contains("Views") {
            for raw in text.split(whereSeparator: \.isNewline) {
                let line = raw.drop(while: { $0 == " " })

                // ONE VALUE AND NOTHING ELSE: a handler, a second parameter or
                // a generic is a different shape of member, and none of them is
                // a property being given a value.
                guard line.hasPrefix("public func "),
                      let open = line.firstIndex(of: "("),
                      let returns = line.range(of: ") -> "),
                      case let inside = line[line.index(after: open)..<returns.lowerBound],
                      !inside.contains(","),
                      !inside.contains("@escaping"),
                      !inside.contains("("),
                      let colon = inside.firstIndex(of: ":")
                else { continue }

                let name = String(line[line.index(line.startIndex, offsetBy: 12)..<open])
                let type = String(inside[inside.index(after: colon)...].drop(while: { $0 == " " }))

                // A view or a protocol's value - a header, a shade - is no value a state carries.
                guard !name.contains("<"), !type.hasPrefix("some "), !type.hasPrefix("any ") else { continue }

                // Keyed by the file: a twin stands beside its value form, in the file of its tier or control, so
                // one type's twin never hides another's missing one.
                if type.hasPrefix("Binding<"), type.hasSuffix(">") {
                    let bare = String(type.dropFirst("Binding<".count).dropLast())

                    twins.insert(path + "|" + name + ":" + bare)
                } else if !type.contains("<"),
                          line[returns.upperBound...].hasPrefix("Modified") || line[returns.upperBound...].hasPrefix("Self") {
                    values.insert(path + "|" + name + ":" + type)
                }
            }
        }

        // A menu, its items and a bar's item are rebuilt with their menu or bar, a scene's settings are its
        // declaration's: no view wears them. The driven text goes per control, its direction differing (bindings.md,
        // driven text): the tier holds the value form.
        let tiersNoViewWears = [
            "Views/Mixins/ItemElement.swift", "Views/Mixins/BarItemElement.swift", "Views/Menus/ToolbarButton.swift",
            "Views/Menus/ToolbarGroup.swift", "Views/Menus/ToolbarLabel.swift", "Views/Menus/ToolbarToggle.swift",
            "Views/Menus/SearchFieldOnBars.swift",
            // A style's own: a control says its picture's place by its label, whose modifiers take a state each.
            "Views/Styles/Styling+Pictures.swift",
            "Views/Menus/Menu.swift", "Views/Structure/Window.swift", "Views/Structure/WindowGroup.swift",
        ]
        // A map's markers are rebuilt with the map, a text's runs with the text; a composed view's configuration
        // changes what it builds, which a state carried past the tree cannot - a gallery's shape, fading and its
        // cards' body, a list's layout, a layout's drag, its mirror and its world, and the look the differ draws
        // inside a split's dividers.
        let perControl = [
            "Views/Mixins/TextualElement.swift|text:String", "Views/Text/Text.swift|text:String",
            "Views/Text/Text.swift|background:Color", "Views/Text/Text.swift|background:Material",
            "Views/Controls/Map.swift|label:String", "Views/Controls/Map.swift|subtitle:String",
            "Views/Controls/Map.swift|role:MapMarkerRole",
            "Views/Collections/CarouselView.swift|layout:CarouselLayout",
            "Views/Collections/CarouselView.swift|fade:Double", "Views/Collections/CarouselView.swift|isSwipeEnabled:Bool",
            "Views/Collections/CarouselView.swift|layoutBodies:LayoutBody",
            "Views/Collections/CarouselView.swift|release:InteractionRelease", "Views/Collections/ItemsView.swift|layout:ItemsLayout",
            "Views/Layouts/Layout.swift|mirrorsRightToLeft:Bool",
            "Views/Mixins/DividedElement.swift|dividerLook:SplitDividerLook",
        ]
        // A bundle of members is handed whole only as a value, and a member of it follows a state by its label:
        // its twins are the labeled forms beside it, one for each member a state drives (bindings.md, binding twins).
        let bundles = ["font:Font": ["font:Double", "font:FontWeight", "font:TextRole", "font:FontAttributes"]]
        let bundled = { (value: String) -> Bool in
            let parts = value.split(separator: "|", maxSplits: 1).map(String.init)
            guard let members = bundles[parts[1]] else { return false }
            return members.allSatisfy { twins.contains(parts[0] + "|" + $0) }
        }
        let missing = values
            .filter { value in
                let parts = value.split(separator: "|")
                let name = parts[1].split(separator: ":")[0]
                let file = parts[0].split(separator: "/").last.map { $0.split(separator: ".")[0].split(separator: "+")[0] }
                // A link is a view over the button's node: what remakes a button remakes it.
                let owner = file.map { $0 == "Link" ? "Button" : String($0) }
                // A brush is handed whole only as a value: its stops are no lane a state rides.
                return !twins.contains(value) && !allowed.contains(String(name)) && !value.hasSuffix(":Brush")
                    && !remaking.contains("\(owner ?? "").\(name)")
                    && !tiersNoViewWears.contains(String(parts[0])) && !perControl.contains(value) && !bundled(value)
            }
            .sorted()

        XCTAssertGreaterThan(values.count, 130, "the scan read almost nothing")
        XCTAssertEqual(missing, [], """
            These value modifiers have no binding twin - write one beside \
            its value form, with the other twins of its type:

            \(missing.joined(separator: "\n"))
            """)
    }

    /// A member that makes its element anew takes no binding twin: a state the host carries past the tree never
    /// reaches the patch the element is made from, so later writes would change nothing on screen.
    func testNoRemakingMemberHasABindingTwin() throws {
        // A key is its owner's: `Picker.kind` remakes a picker, and `Map.kind` is another key.
        let remaking = Set(LibraryContracts.remaking.map(\.name))
        let owners = Dictionary(uniqueKeysWithValues: LibraryContracts.all.map { (String(describing: $0), $0.name) })
        var twinned: [String] = []

        for (path, text) in try SourceTree.allSources() where path.contains("Views") {
            for match in text.matches(of: /twin\((\w+Contract)\.(\w+), by:/) {
                let owner = try XCTUnwrap(owners[String(match.1)], "\(match.1) is no library contract")
                if remaking.contains("\(owner).\(match.2)") { twinned.append("\(path): \(match.1).\(match.2)") }
            }
        }

        XCTAssertEqual(twinned, [], "a remaking member is written by value, read in the body")
    }

    /// THE SIBLING OF THE MODIFIER GUARD, for the modifiers it cannot see.
    ///
    /// `testEveryModifierIsExercised` scans for a property being WRITTEN, so a
    /// modifier whose whole body is an `addHandler` is invisible to it: no
    /// property key, nothing to miss.
    ///
    /// Every event a `Views/` file subscribes must therefore be named by some
    /// test or carried by a case - an event is fired by a test rather than
    /// described in a message - and it is the promise that would have caught
    /// these two.
    func testEveryEventModifierIsExercised() throws {
        var subscribed: Set<String> = []

        for file in try SourceTree.controlSources() {
            subscribed.formUnion(try SourceTree.handlerKeys(in: file))
        }

        // Anywhere in the active Swift suites: an event is proved by a test
        // firing it or by a case carrying it.
        let named = try (SourceTree.testSources().map(\.text)
            + Self.cases.flatMap { Differ().reconcile(nil, with: $0.node).patch.subtree.flatMap { $0.eventNames.map(\.name) } })
            .joined(separator: "\n")

        let missing = subscribed
            .filter { !named.contains($0) }
            .sorted()

        XCTAssertGreaterThan(subscribed.count, 29, "the scan read almost nothing")
        XCTAssertEqual(missing, [], """
            These events a control subscribes are named by no test:

            \(missing.joined(separator: ", "))

            An event modifier writes no property, so the modifier guard cannot \
            see it. Fire it in a test - ChangesTests is where the reported \
            properties live - or the renderer's half of it is code nobody runs.
            """)
    }

    /// A control with no case at all, which is the same hole one modifier wide:
    /// a type a `Views/` file describes and no case ever builds.
    func testEveryControlHasACase() throws {
        let covered = Set(Self.cases.map { $0.name })
        var read = 0

        for source in try SourceTree.controlSources() {
            for type in try SourceTree.nodeTypes(in: source).sorted()
            where !SourceTree.notViews.contains(type) {
                read += 1
                XCTAssertTrue(covered.contains(type), """
                    \(source) describes \(type), which has no case in \
                    ControlTests.

                    Every control is built here with everything it can do, and \
                    its patch held to its contract. A control without one is a \
                    control nothing checks a host against.
                    """)
            }
        }

        XCTAssertGreaterThan(read, 30, "the scan read almost nothing")
    }

    /// The shared tier, deliberately covered in one place rather than in every
    /// control's case.
    func testTheSharedTierIsCoveredOnce() throws {
        let tiers = try XCTUnwrap(Self.cases.first { $0.sources == SourceTree.sharedTier })
        let declared = try SourceTree.sharedTier.reduce(into: Set<String>()) {
            $0.formUnion(try SourceTree.propertyKeys(in: $1))
        }

        // Worth stating rather than implying: this is a real number of
        // properties, and it is covered once.
        XCTAssertGreaterThan(declared.count, 30)
        XCTAssertEqual(Self.propertyKeys(in: tiers.node).intersection(declared), declared)
    }

    /// EVERY PROPERTY OF EVERY CONTRACT IS CARRIED, read from the contracts
    /// rather than from the sources. An element with cases carries each
    /// property of its own in them, and every property of every contract, a
    /// tier's and a structure element's included, is carried by some case,
    /// described, driven or read by its key, or built by a test that reads it off the node.
    func testEveryPropertyOfEveryContractIsCarried() throws {
        let rendered = Self.cases.reduce(into: Set<String>()) { $0.formUnion(Self.carriedNames(in: $1.node)) }
        let tests = try SourceTree.testSources().map(\.text).joined(separator: "\n")
        var carried: [String: Set<String>] = [:]
        var missing: [String] = []

        for control in Self.cases {
            carried[control.node.type.name, default: []].formUnion(Self.carriedNames(in: control.node))
        }

        for contract in LibraryContracts.elements {
            guard let names = carried[contract.nodeType.name] else { continue }

            for member in contract.members where member is any PropertyMember && !names.contains(member.name) {
                missing.append("\(contract.name).\(member.name) is in no case of its element")
            }
        }

        for contract in LibraryContracts.all {
            for member in contract.members
            where member is any PropertyMember
                && !rendered.contains(member.name)
                && !Self.reads(member.name, in: tests) && !Self.reads("\(contract.name).\(member.name)", in: tests) {
                missing.append("\(contract.name).\(member.name) is carried by no case and built by no test")
            }
        }

        XCTAssertEqual(missing, [], """
            A property no case carries is one a host can leave out without \
            anything failing. Give the element's case the modifier.
            """)
    }

    /// Whether a test builds a property or reads it off a patch: the modifier,
    /// the subscript by token or by name, or the key of the values it expects.
    private static func reads(_ name: String, in tests: String) -> Bool {
        tests.contains(".\(name)(") || tests.contains("properties[.\(name)]")
            || tests.contains("properties[\"\(name)\"]") || tests.contains("\"\(name)\": ")
    }

    /// Every property a tree describes, every one it drives and every one it reads by key, the root's
    /// and its children's. Materialized first, as `propertyKeys` is.
    private static func carriedNames(in node: Node) -> Set<String> {
        var node = node
        node.materialize()
        node.readAsDescribed()

        let own = Set(node.properties.keys.map { $0.memberName }).union(node.driven.keys.map { $0.memberName })
            .union(node.shownReadings.map { $0.property.memberName })

        return node.children.reduce(into: own) { names, child in
            names.formUnion(carriedNames(in: child))
        }
    }

    // MARK: - Two-way inputs

    /// A binding is what a two-way input IS: the state handed to the host,
    /// which writes the user's every report back onto it.
    func testATwoWayInputWritesBackWhatArrives() {
        let text = State("")
        let toggled = State(false)
        let volume = State(0.0)
        let due = State(LocalDate(year: 2026, month: 1, day: 1))
        let ticked = State(false)
        let servings = State(0.0)
        let query = State("")
        let alarm = State(LocalTime(hour: 0, minute: 0))

        let renders = Renders()

        // Rendered for the numbers the states are issued, which is what the
        // host's writes below are addressed by.
        _ = renders.render(Node(type: "Stack", children: [
            TextField(text.projectedValue).node,
            TextEditor(text.projectedValue).id("editor").node,
            Toggle(toggled.projectedValue).kind(.switch).node,
            Slider(volume.projectedValue).node,
            DatePicker(due.projectedValue).node,
            Toggle(ticked.projectedValue).kind(.checkbox).id("checkBox").node,
            Stepper(servings.projectedValue).id("stepper").node,
            SearchField(query.projectedValue).id("search").node,
            TimePicker(alarm.projectedValue).id("time").node,
        ]))

        // What the user TYPES is the HOST's own write onto the text state,
        // whole - a TextField and a TextEditor over one state are two fields the
        // same words land on.
        typed(text.number, "Ada")
        typed(text.number, "Notes")
        // A switch and a box are the HOST's own writes onto
        // plain ties, not events.
        moved(toggled.number, to: 1)
        // A slider's and a stepper's report is the HOST's own write onto the
        // channel it walks, not an event.
        dragged(volume.number, to: 12.5)
        // A chosen day is three lanes and a chosen time four, landed the same way.
        moved(due.number, to: [2026, 8, 2], mask: 0b111)
        moved(ticked.number, to: 1)
        dragged(servings.number, to: 4)
        typed(query.number, "al")
        moved(alarm.number, to: [9, 30, 0, 0], mask: 0b1111)

        XCTAssertEqual(text.wrappedValue, "Notes")
        XCTAssertTrue(toggled.wrappedValue)
        XCTAssertEqual(volume.wrappedValue, 12.5)
        XCTAssertEqual(due.wrappedValue, LocalDate(year: 2026, month: 8, day: 2))
        XCTAssertTrue(ticked.wrappedValue)
        XCTAssertEqual(servings.wrappedValue, 4)
        XCTAssertEqual(query.wrappedValue, "al")
        XCTAssertEqual(alarm.wrappedValue, LocalTime(hour: 9, minute: 30))
    }

    /// A day READS AND WRITES its text form - year, month and day, hyphen-separated,
    /// the year at least four digits and a minus before one before the first -
    /// and what it writes it reads back.
    func testADayIsReadAndWrittenAsYearMonthDay() {
        XCTAssertEqual(LocalDate(year: 2026, month: 8, day: 2).text, "2026-08-02")
        XCTAssertEqual(LocalDate("2026-8-2"), LocalDate(year: 2026, month: 8, day: 2), "leading zeros or not")
        XCTAssertEqual(LocalDate(year: 987, month: 1, day: 5).text, "0987-01-05")
        XCTAssertEqual(LocalDate(year: -5, month: 3, day: 1).text, "-0005-03-01", "a minus before the digits")
        XCTAssertEqual(LocalDate("-2026-08-02")?.year, -2026)

        for day in [
            LocalDate(year: -5, month: 3, day: 1), LocalDate(year: 0, month: 12, day: 31),
            LocalDate(year: 2026, month: 8, day: 2), LocalDate(year: 12345, month: 6, day: 7),
            LocalDate(year: Int.min, month: 3, day: 1), LocalDate(year: Int.max, month: 2, day: 29),
        ] {
            XCTAssertEqual(LocalDate(day.text), day, "\(day.text) reads back as the day it was written from")
        }
    }

    /// Text of another shape is no day - an empty part, a sign where none belongs, a letter - so a value that did
    /// not survive the trip shows where it is read.
    func testTextOfAnotherShapeIsNoDay() {
        for text in [
            "2026--08-02", "2026-08-02-", "+2026-08-02", "2026-+8-02", "--2026-08-02", "2026-08", "2026/08/02",
            "2026-08-0x", "", "-", " 2026-08-02",
        ] {
            XCTAssertNil(LocalDate(text), text)
        }
    }

    /// A time of day READS AND WRITES its text form, which is a convenience for
    /// an author and not the form it travels in: in the patch it is its numbers,
    /// for the reason a date is - a formatter would mean ICU. The patch's rule is
    /// `testATwoWayInputWritesBackWhatArrives`, which lands a time as three
    /// numbers, and the TimePicker case.
    func testATimeOfDayReadsAndWritesItsTextForm() {
        XCTAssertEqual(LocalTime(hour: 9, minute: 5).text, "09:05:00")
        XCTAssertEqual(LocalTime(hour: 21, minute: 5, second: 30).text, "21:05:30")

        // Read back in the full form, and in the shorter one a hand would
        // write.
        XCTAssertEqual(LocalTime("21:05:30"), LocalTime(hour: 21, minute: 5, second: 30))
        XCTAssertEqual(LocalTime("09:30"), LocalTime(hour: 9, minute: 30))

        // Nil rather than midnight, so a value that did not survive the trip is
        // visible.
        XCTAssertNil(LocalTime("half past nine"))
        XCTAssertNil(LocalTime("9"))

        XCTAssertLessThan(LocalTime(hour: 9, minute: 30), LocalTime(hour: 9, minute: 31))

        // Exactly three digits of millisecond, for text an author hands in.
        // now() answers as four numbers, not as this, and the text form drops
        // the milliseconds again on the way out.
        XCTAssertEqual(
            LocalTime("21:05:30.125"),
            LocalTime(hour: 21, minute: 5, second: 30, millisecond: 125))
        XCTAssertEqual(LocalTime(hour: 9, minute: 5, second: 1, millisecond: 500).text, "09:05:01")
        XCTAssertNil(LocalTime("21:05:30.12"), "two digits is a truncated value, not 120ms")
        XCTAssertNil(LocalTime("21:05:30.abc"))

        // Only digits, in every part, as a day reads: a sign, an empty part or
        // a separator at an end is no time.
        for text in ["+9:30", "09:-30", "09::30", "09:30:", ":09:30", "09:30:05.", "09:30:05.+12", "09:30:+5"] {
            XCTAssertNil(LocalTime(text), text)
        }

        XCTAssertLessThan(
            LocalTime(hour: 9, minute: 30, second: 1, millisecond: 100),
            LocalTime(hour: 9, minute: 30, second: 1, millisecond: 200))
    }

    /// The rule that makes the two forms mix: a typed handler written after a
    /// binding runs BESIDE the binding's write, not instead of it.
    ///
    /// A handler that REPLACED it would stop the field reporting anything
    /// without a word - which is why the typed modifiers go through
    /// `addHandler`, and why nothing public replaces a handler at all.
    func testATypedHandlerRunsBesideTheBindingRatherThanReplacingIt() {
        let text = State("")
        var seen: [String] = []

        let renders = Renders()
        let patch = renders.render(
            TextField(text.projectedValue)
                .onTextChanged { seen.append($0) }
                .node)

        // The host lands the typed words on the state first and raises the
        // event after, which is the order a handler relies on.
        typed(text.number, "Ada")
        renders.fire(handler(patch, "textChanged"), with: [.string("Ada")])

        XCTAssertEqual(text.wrappedValue, "Ada")
        XCTAssertEqual(seen, ["Ada"])
        XCTAssertNotNil(patch.driven?[.text], "the field is driven by the state")
    }

    /// The same rule in the other order: the binding written AFTER the handler
    /// must not replace it. A binding that stored its write-back directly
    /// would kill the handler in `.onToggled { } .isOn($chosen)` without a
    /// word.
    func testABindingWrittenAfterAHandlerRunsBesideIt() {
        let chosen = State(false)
        var seen: [Bool] = []
        var stateAsTheHandlerRan: [Bool] = []

        let renders = Renders()
        let patch = renders.render(
            Toggle().kind(.checkbox)
                .onToggled {
                    seen.append($0)
                    stateAsTheHandlerRan.append(chosen.wrappedValue)
                }
                .isOn(chosen.projectedValue)
                .node)

        // The choice is the HOST's write onto the plain tie, landed before the
        // event it raises beside it - so the handler reads the state already
        // written, wherever it was written in the chain.
        moved(chosen.number, to: 1)
        renders.fire(handler(patch, "toggled"), with: [.bool(true)])

        XCTAssertTrue(chosen.wrappedValue)
        XCTAssertEqual(seen, [true])
        XCTAssertEqual(stateAsTheHandlerRan, [true])
    }

    /// A second handler for the same event runs beside the first - on a Link
    /// too, where the replacing primitive would run only the last one
    /// written.
    func testASecondHandlerRunsBesideTheFirst() {
        var seen: [String] = []

        let renders = Renders()
        let patch = renders.render(
            Link("Terms", address: "https://www.swift.org/legal")
                .onClicked { seen.append("first") }
                .onClicked { seen.append("second") }
                .node)

        renders.fire(handler(patch, "clicked"))

        XCTAssertEqual(seen, ["first", "second"],
            "Both handlers run, in the order they were written.")
    }

    /// The same promise on the non-view items, which each carry their typed
    /// event modifier by hand: one that ASSIGNED the handler would let a
    /// second silently replace the first while "every typed event modifier
    /// composes" stood written on Button. A ToolbarButton and a Marker
    /// stand for the family - MenuItem is the same two lines.
    func testASecondHandlerOnAnItemRunsBesideTheFirst() {
        var seen: [String] = []

        let renders = Renders()
        let bar = renders.render(
            ToolbarButton("Save")
                .onClicked { seen.append("first") }
                .onClicked { seen.append("second") }
                .node)

        renders.fire(handler(bar, "clicked"))

        XCTAssertEqual(seen, ["first", "second"])

        seen = []
        let pin = renders.render(
            MapMarker("Office", at: MapLocation(latitude: 52.23, longitude: 21.01))
                .onSelected { seen.append("first") }
                .onSelected { seen.append("second") }
                .node)

        renders.fire(handler(pin, "selected"))

        XCTAssertEqual(seen, ["first", "second"])
    }

    /// A payload of the wrong KIND leaves the binding alone - the rule every
    /// gesture follows, now on the typed value events too. Nothing is parsed
    /// anywhere: the value arrives under its tag and the typed accessor
    /// answers nil for every other arm.
    func testAPayloadOfTheWrongKindLeavesTheSelectionAlone() {
        let size = State("M")

        let renders = Renders()
        let patch = renders.render(Picker(["S", "M", "L"], selection: size.projectedValue).node)

        renders.fire(handler(patch, "selectedIndexChanged"), with: [.string("not-a-number")])

        XCTAssertEqual(size.wrappedValue, "M")
    }

    /// A value the PLATFORM moves - the scroller's offset, which the platform
    /// keeps read-only - comes back into the state as the host's own write: the host
    /// writes the image by the number the state was issued, and the state reads
    /// what it wrote.
    func testAReportedPropertyWritesIntoItsBinding() {
        let scrolled = State(Point.zero)

        let renders = Renders()
        renders.render(
            ScrollView {
                Text("content")
            }
            .scrollOffset(scrolled.projectedValue)
            .node)

        slid(scrolled.number, to: Point(x: 0, y: 120))

        XCTAssertEqual(scrolled.wrappedValue.y, 120)
    }

    /// A number crosses as its own bits, so no locale can garble it on the
    /// way and there is nothing here to parse. What is left to get wrong is the
    /// SHAPE: a payload that is not a number leaves the handler alone rather
    /// than landing on a zero nobody dragged to - which is why the value fired
    /// is text that LOOKS like a number under some separator.
    func testAValueOfTheWrongKindLeavesTheBindingAlone() {
        let volume = State(0.0)
        var seen: [Double] = []

        let renders = Renders()
        let patch = renders.render(
            Slider(volume.projectedValue)
                .onValueChanged { seen.append($0) }
                .node)

        renders.fire(handler(patch, "valueChanged"), with: [.string("12,5")])

        XCTAssertEqual(seen, [])
        XCTAssertEqual(volume.wrappedValue, 0)
    }

    /// A navigation that arrives with no reason still reports, because the
    /// url and the outcome beside it are perfectly good.
    ///
    /// Measured on Windows: a web view's FIRST navigation - the source it was
    /// handed before its browser existed - arrives with a reason no
    /// `WebNavigationKind` member names, and the host has nothing to
    /// translate it onto but `.unknown`. Refusing that report would leave a
    /// page loaded on screen while the interface still said nothing had, with
    /// only a second navigation ever reporting. An unknown member degrades; a
    /// wrong SHAPE still refuses, which is the test below.
    func testANavigationWithNoReasonStillReports() {
        var seen: [WebNavigationEnd] = []

        let renders = Renders()
        let patch = renders.render(
            WebView("https://example.com")
                .onNavigated { seen.append($0) }
                .node)

        renders.fire(handler(patch, "navigated"), with: [
            .enumeration(WebNavigationResult.success.rawValue),
            .enumeration(WebNavigationKind.unknown.rawValue),
            .string("https://example.com/"),
        ])

        XCTAssertEqual(seen.count, 1)
        XCTAssertEqual(seen.first?.result, .success)
        XCTAssertEqual(seen.first?.kind, .unknown)
        XCTAssertEqual(seen.first?.address, "https://example.com/")

        // `.unknown` is what this platform actually reports, and it has a case
        // of its own; the RULE is wider than that one member, so a number
        // neither side declares reads as unknown too rather than taking the
        // report down with it.
        renders.fire(handler(patch, "navigated"),
            with: [.enumeration(9), .enumeration(9), .string("https://example.com/")])

        XCTAssertEqual(seen.count, 2)
        XCTAssertEqual(seen.last?.result, .unknown)
        XCTAssertEqual(seen.last?.kind, .unknown)
    }

    /// The other half of the same rule: a value of the wrong KIND is a
    /// garbled payload rather than a reason the platform left unnamed, so nothing runs -
    /// a report invented from rubbish is worse than a report not made.
    func testANavigationReportOfTheWrongShapeLeavesTheHandlerAlone() {
        var seen: [WebNavigation] = []

        let renders = Renders()
        let patch = renders.render(
            WebView("https://example.com")
                .onNavigating { seen.append($0) }
                .node)

        // The reason as a plain NUMBER where a member is wanted - what a host
        // that stopped translating would send.
        renders.fire(handler(patch, "navigating"), with: [
            .number(Double(WebNavigationKind.newPage.rawValue)),
            .string("https://example.com/"),
        ])

        XCTAssertTrue(seen.isEmpty)
    }

    // MARK: - Support

    private func handler(_ patch: HostPatch?, _ event: EventKey) -> Int {
        patch?.events?[event] ?? -1
    }

    /// Every property name in a tree, the case's own and its children's.
    /// The node is materialized first: a container keeps its content in a
    /// closure until it is described, and this walk reads raw trees.
    private static func propertyKeys(in node: Node) -> Set<String> {
        var node = node
        node.materialize()
        node.readAsDescribed()

        // A property driven from a state is carried as much as one stated, and so is one read by its key.
        let carried = Set(node.properties.keys.map { $0.memberName }).union(node.driven.keys.map { $0.memberName })
            .union(node.shownReadings.map { $0.property.memberName })

        return node.children.reduce(into: carried) { names, child in
            names.formUnion(propertyKeys(in: child))
        }
    }
}

/// A phase a pan and two fingers move: where a layout is panned to, how far it is turned, and how large it stands.
private struct ControlDial: LayoutParameters {
    var x = 0.0
    var y = 0.0
    var turn = 0.0
    var size = 1.0

    static var axes: [WritableKeyPath<ControlDial, Double>] { [\.x, \.y, \.turn, \.size] }
}
