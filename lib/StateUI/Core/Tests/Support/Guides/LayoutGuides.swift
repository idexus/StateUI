// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of what places views.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let layoutGuides: [Guide] = [
        (StackContract.self, #"""
            ## In a row, in a column

            `HStack` places its children in the order they are read, `VStack` from top to bottom. Both make a `Stack`, whose axis can
            change with a state while its children stay the same views:

            ```swift
            @State var narrow = false
            @State var name = ""

            VStack {
                Stack(narrow ? .vertical : .horizontal) {
                    Text("Name")
                    TextField($name)
                }
                .spacing(8)
                Toggle("Narrow", isOn: $narrow)
            }
            .spacing(16)
            .padding(24)
            ```

            `.spacing` is the gap between children, `.padding` the room inside the stack's edge, `.margin` the room outside it.

            ## Where a child stands

            Along the axis children follow one another; a [Spacer](Spacer.md) takes what is left. Across it each fills the
            stack, unless it says its place:

            ```swift
            VStack {
                Text("At the start").alignment(horizontal: .start)
                Text("In the middle").alignment(horizontal: .center)
                Text("At the end").alignment(horizontal: .end)
            }
            .width(240)
            ```

            In a row `.alignment(vertical: .firstBaseline)` rests words of different sizes on one line:

            ```swift
            HStack {
                Text("Total").alignment(vertical: .firstBaseline)
                Text("€120").font(.size(34)).alignment(vertical: .firstBaseline)
            }
            .spacing(8)
            ```

            A row short of room takes it from its texts, which wrap; buttons and pictures keep their width.

            ## Onto the next line

            `.wraps(true)` starts a new line when the next child does not fit: tags, a row of commands.

            ```swift
            let tags = ["Swift", "Layout", "State", "Motion", "Native", "Channel"]

            HStack {
                ForEach(tags) { tag in
                    HStack { Text(tag) }
                        .padding(horizontal: 10, vertical: 4)
                        .background(.lightGray)
                        .shape(.capsule)
                }
            }
            .wraps(true)
            .spacing(8)
            .lineSpacing(12)
            ```

            ## A card

            A stack paints its own box, so content needs no view around it:

            ```swift
            VStack {
                Text("Cheese").font(.headline)
                Text("Aged twelve months")
            }
            .spacing(4)
            .padding(14)
            .background(.white)
            .shape(.roundedRectangle(10))
            .stroke(.lightGray)
            .lineWidth(1)
            ```

            `.clipsContent(true)` cuts a picture inside to the card's corners.

            ## Children that come and go

            `ForEach` makes a child of each value, and an `if` shows one. A child that comes, goes or moves can travel there:

            ```swift
            struct Tasks: View {
                @State private var tasks = ["Milk", "Bread"]

                var body: some View {
                    VStack {
                        ForEach(tasks) { task in
                            Text(task).transition(.symmetric(.opacity))
                        }
                        Button("Add") { tasks.insert("Item \(tasks.count + 1)", at: 0) }
                    }
                    .spacing(6)
                    .motionLaw(.spring(response: .milliseconds(300)))
                }
            }
            ```

            ## Choose something else for

            | You want | Write |
            | --- | --- |
            | columns shared by several rows | a [Grid](Grid.md) |
            | views over one another | a [ZStack](ZStack.md) |
            | more than a screen of rows | an [ItemsView](ItemsView.md) |
            | content longer than the screen | a stack in a [ScrollView](ScrollView.md) |
            | a rule of your own | a [Layout](Layout.md) |
            """#),

        (GridContract.self, #"""
            ## Rows and columns

            A grid names its rows and columns, and each child the cell it stands in. A row or a column left out is the first:

            ```swift
            @State var name = ""
            @State var city = ""

            Grid {
                Text("Name")
                TextField($name).gridColumn(1)
                Text("City").gridRow(1)
                TextField($city).gridRow(1).gridColumn(1)
                Button("Save") { name = "" }
                    .gridRow(2)
                    .gridColumnSpan(2)
            }
            .rows(.automatic(count: 3))
            .columns(.automatic, .fill)
            .rowSpacing(8)
            .columnSpacing(12)
            ```

            | Length | Takes |
            | --- | --- |
            | `.automatic` | what its content needs |
            | `.fixed(80)` | 80 units |
            | `.fill` | a share of what is left |
            | `.proportional(2)` | two shares of it |

            Each takes `count:` for several alike: `.columns(.fill(count: 3))`. A row nobody defines is a `.fill`: two rows of
            children and no `.rows` halve the grid's height, so write `.rows(.automatic(count: 2))` for rows as tall as their content. A list
            worked out as the program runs is taken too, `.columns(widths.map { .fixed($0) })`; each entry is a `GridTracks`.

            ## Choosing cells and tracks by width

            Give `rows(byWidth:)` and `columns(byWidth:)` a `Thresholds` rule. The same label applies to
            `gridRow`, `gridColumn`, `gridRowSpan` and `gridColumnSpan` on each child. All six read
            the enclosing grid's width inside its padding. See [the two fields](../interface/layout.md#as-the-room-changes).
            The width is the grid's own width in points, less its horizontal padding. A rule uses its base value
            when the measurement offers no width. `.from(480, value)` takes effect at 480, and `map` computes
            values for the same thresholds when the rule is created.

            Moving the cell matters. A child left in column 1 still asks the grid for a second column,
            even when the new track list names only one.

            ## A page: a bar, content, a footer

            The most used grid is one column where the middle fills:

            ```swift
            @State var chosen: String? = nil

            Grid {
                Text("Inbox").font(.title).padding(12)
                ItemsView(["Anna", "Jan", "Ola"]) { Text($0).padding(12) }
                    .selection($chosen)
                    .gridRow(1)
                Text(chosen ?? "Nothing chosen").padding(12).gridRow(2)
            }
            .rows(.automatic, .fill, .automatic)
            ```

            A list and a web view have no height of their own, so the `.fill` row is what gives them one.

            ## From data, and as the width changes

            Tracks and cells are values, so they may be worked out; the same children travel to their new cells:

            ```swift
            struct Tiles: View {
                @State private var columns = 2
                private let colors: [Color] = [.tomato, .gold, .teal, .steelBlue, .indigo, .orange]

                var body: some View {
                    Grid {
                        ForEach(0..<colors.count) { index in
                            Rectangle()
                                .fill(colors[index])
                                .cornerRadius(8)
                                .gridRow(index / columns)
                                .gridColumn(index % columns)
                        }
                    }
                    .columns(.fill(count: columns))
                    .rows(.fixed(60, count: (colors.count + columns - 1) / columns))
                    .rowSpacing(8)
                    .columnSpacing(8)
                    .samples(\.layoutFrame.width) { width in
                        let fits = max(1, Int(width / 140))
                        if fits != columns { columns = fits }
                    }
                }
            }
            ```

            Many items in columns are an [ItemsView](ItemsView.md) of `.grid(minimumItemWidth:spacing:)`, which builds only those in
            sight. Two children in one cell lie one over another, the later on top unless `.zIndex` says otherwise.
            """#),

        (ZStackContract.self, #"""
            ## One over another

            Each child is placed in the whole room by its own alignment; a later one lies over an earlier one:

            ```swift
            @State var unread = 3

            ZStack {
                Image("avatar.png").width(56).height(56)
                HStack { Text("\(unread)").textColor(.white).font(.size(12)) }
                    .padding(horizontal: 6, vertical: 1)
                    .background(.firebrick)
                    .shape(.capsule)
                    .alignment(horizontal: .end, vertical: .top)
            }
            .width(64)
            .height(64)
            ```

            `.zIndex(1)` lifts a child over the others without moving it.

            ## A part of the room

            `.area` gives a child a rectangle of the room, in shares of it or in units:

            ```swift
            ZStack {
                Rectangle().fill(.lightGray)
                Rectangle()
                    .fill(.steelBlue)
                    .area(.proportional(Rect(x: 0, y: 0.5, width: 0.5, height: 0.5)))
                Text("Pinned")
                    .area(.absolute(Rect(x: 12, y: 12, width: 80, height: 24)))
            }
            .height(140)
            ```

            ## Something over the content

            A message over a list, a shade while the user waits. A layer that should not take the user's hand says
            `.letsInputThrough(true)`:

            ```swift
            struct Editor: View {
                @State private var text = ""
                @State private var saving = false

                var body: some View {
                    ZStack {
                        TextEditor($text)
                        if saving {
                            ZStack {
                                Surface(.black.opacity(0.2))
                                Spinner(true).width(32).height(32)
                                    .alignment(horizontal: .center, vertical: .center)
                            }
                        }
                    }
                    .height(160)
                }
            }
            ```

            What stays over every page of a window is an [Overlay](Overlay.md); a page over the window a [Sheet](Sheet.md). A figure
            of many positions worked out by a rule is a [Layout](Layout.md).
            """#),

        (LayoutContract.self, #"""
            ## When to write one

            For an arrangement no stack or grid makes: a circle, a wheel of cards, a timeline. A `Layout` takes your items, a view for
            each, and a closure answering where each is:

            ```swift
            import StateUI
            import StateUIFoundation

            struct Dial: View {
                private let hours = Array(1...12)

                var body: some View {
                    Layout(hours) { hour in
                        Text("\(hour)").textAlignment(horizontal: .center)
                    } placements: { context in
                        let radius = min(context.bounds.width, context.bounds.height) / 2 - 16
                        return hours.map { hour in
                            let angle = Double(hour) / 12 * 2 * Double.pi
                            return Placement(Rect(
                                x: context.bounds.width / 2 + radius * sin(angle) - 16,
                                y: context.bounds.height / 2 - radius * cos(angle) - 12,
                                width: 32, height: 24))
                        }
                    }
                    .width(200)
                    .height(200)
                }
            }
            ```

            The first placement is the first item's. A `Placement` carries a rectangle, and where wanted a transform, an opacity and
            a `zIndex`.

            ## A size of its own

            Where the parent gives no height, `.measure` says one, with the same arithmetic. `context.subviews[i].sizeThatFits()`
            measures a child:

            ```swift
            struct Staircase: View {
                var body: some View {
                    Layout(["One", "Two", "Three"]) { step in
                        Text(step)
                    } placements: { context in
                        context.subviews.indices.map { index in
                            Placement(Rect(x: Double(index) * 40, y: Double(index) * 28, width: 80, height: 24))
                        }
                    }
                    .measure { context in
                        Size(width: 80 + Double(context.subviews.count - 1) * 40, height: Double(context.subviews.count) * 28)
                    }
                }
            }
            ```

            ## Moved by a state or a hand

            `parameters:` hands the placements a number from a state. The host places the children anew on every frame of its way,
            and nothing is built again. `.interaction` lets the user's hand move the same number:

            ```swift
            struct Cards: View {
                @State private var front = 0.0
                private let names = ["Mural", "Nebula", "Ridge"]

                var body: some View {
                    VStack {
                        Layout(names, parameters: $front) { name in
                            Text(name).textAlignment(horizontal: .center)
                        } placements: { context, front in
                            (0..<3).map { index in
                                Placement(Rect(
                                    x: (Double(index) - front) * 120 + context.bounds.width / 2 - 50, y: 0,
                                    width: 100, height: context.bounds.height))
                            }
                        }
                        .interaction(
                            .value($front, gesture: .translation(.horizontal, unit: .frontItem))
                                .reversed(true).range(0...2).snaps(.every(1)))
                        .height(80)
                        Button("First") { front = 0 }
                    }
                }
            }
            ```

            A swipeable row of cards is ready made: `CarouselView(items) { … }.layout(.fan)`. The whole of custom layouts - gestures on
            one child, keyframes, following places - is in [Custom layout](../interface/custom-layout.md).
            """#),

        (SplitViewContract.self, #"""
            ## Panels the user resizes

            Panels are side by side, or one over another, with a divider between neighbors. `.splitLength` says how much each
            starts with, `.minimumWidth` how far it may shrink:

            ```swift
            @State var draft = "# Title"

            SplitView(.horizontal) {
                TextEditor($draft)
                    .splitLength(.proportional(2))
                    .minimumWidth(160)
                Text(draft)
                    .minimumWidth(120)
            }
            .height(240)
            ```

            | `.splitLength` | The panel starts with |
            | --- | --- |
            | `.fill`, unless said | a share of the room |
            | `.proportional(2)` | two shares |
            | `.fixed(240)` | 240 units, and keeps them: its divider does not move |
            | `.automatic` | what its content asks |

            A split can be in a panel of another. The keyboard reaches a divider: the arrows move it, Escape takes a drag back.

            ## Keeping the sizes

            Lend it a state and the sizes the user gives are a value: kept with the window, or put back:

            ```swift
            extension SceneKey where Value == SplitViewLayout {
                static var editorSplit: Self { Self("editorSplit") }
            }

            struct Workspace: View {
                @State(sceneKey: .editorSplit) private var sizes = SplitViewLayout()

                var body: some View {
                    VStack {
                        SplitView(.horizontal, layout: $sizes) {
                            Text("Files").id("files").minimumWidth(120)
                            Text("Editor").id("editor")
                        }
                        .height(240)
                        Button("Reset sizes") { sizes = SplitViewLayout() }
                    }
                }
            }
            ```

            Name the panels by `.id`, so a size stays with its panel when others come or go.

            To hide a panel from code, give it a share of nothing; `nil` gives back its own:

            ```swift
            struct Files: View {
                @State private var sizes = SplitViewLayout()

                var body: some View {
                    VStack {
                        SplitView(.horizontal, layout: $sizes) {
                            Text("Files").id("files")
                            Text("Editor").id("editor")
                        }
                        .height(240)
                        Button("Hide files") {
                            sizes[panel: .text("files"), along: .horizontal] =
                                SplitPanelAdjustment(declared: .fill, value: .proportional(0))
                        }
                        Button("Show files") { sizes[panel: .text("files"), along: .horizontal] = nil }
                    }
                }
            }
            ```

            `declared:` is the panel's `.splitLength`, and another one is passed over. A panel with a `.minimumWidth` stops there; to
            take it away, write an `if` around it.

            ## The divider

            `.dividerLook(.line)`, `.capsule` or `.dots` chooses a look, `.dividerThickness(8)` its room, and `.divider { … }` draws
            your own ([SplitDivider](SplitDivider.md)). A divider takes 6 units unless you say; dots take 4, and 6 on a phone or a tablet.

            A list of places beside a page, sliding over it on a phone, is a [SidebarView](SidebarView.md).
            """#),

        (SplitDividerContract.self, #"""
            ## A look of your own

            Use `.divider` on a [SplitView](SplitView.md) to draw each divider. The split handles dragging, keyboard
            input and accessibility. Your closure receives a `SplitDividerContext` describing the current state.

            ```swift
            SplitView(.horizontal) {
                Text("Source")
                Text("Preview")
            }
            .dividerThickness(10)
            .divider { divider in
                Capsule()
                    .fill(divider.isResizing ? .accent : .gray)
                    .width(3)
                    .height(24)
                    .opacity(divider.isRevealed ? 1 : 0)
            }
            .height(160)
            ```

            | Property | Meaning |
            | --- | --- |
            | `isHovered` | the pointer is over the divider |
            | `isFocused` | the divider has keyboard focus |
            | `isResizing` | the user is resizing the panels |
            | `isRevealed` | the split is showing its divider hints |
            | `isAdjustable` | the neighboring panels can change size |
            | `orientation` | the direction of the divider itself. A horizontal split has vertical dividers |

            The three ready looks need no drawing: `.dividerLook(.line)`, `.capsule`, `.dots`.
            """#),
    ]
}
