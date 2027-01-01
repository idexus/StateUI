// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of what every view has, and every layout.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let tierViewGuides: [Guide] = [
        (ViewContract.self, #"""
            ## Find it here

            | You want | Write |
            | --- | --- |
            | the view at the end, in the middle, filling its room | [`.alignment`](#its-place) |
            | room around it | [`.margin`](#its-place) |
            | a cell of a grid, a part of a `ZStack`, a panel's length | [`.gridRow`, `.area`, `.splitLength`](#its-place) |
            | to hear a tap, a long press, a swipe | [`.onTapped`](#the-users-hand) and the rest |
            | the hand to move it | [`.interaction`](#the-users-hand) |
            | to drag it onto another, to take a file | [`.dragText`, `.onDropped`](#drag-and-drop) |
            | its commands on the other mouse button | [`.contextMenu`](../ContextMenu.md) |
            | it to come and go with a movement | [`.transition`](#coming-and-going) |
            | how large it came out | [`.samples(\.layoutFrame)`](#where-it-came-out) |
            | its size, its opacity, words for a screen reader | [VisualElement](VisualElement.md) |

            ## Its place

            `.alignment` says how a view uses the room its layout gives it: `.fill`, unless said, or at one side with only the
            size it asks for. `.margin` keeps its neighbors away:

            ```swift
            VStack {
                Text("Fills the width").background(.lightGray)
                Text("As wide as its words")
                    .background(.lightGray)
                    .alignment(horizontal: .end)
                    .margin(horizontal: 0, vertical: 12)
            }
            .width(240)
            ```

            Horizontal sides are `.start`, `.center` and `.end`, which follow the writing direction; vertical ones `.top`,
            `.center`, `.bottom` and, in a row, `.firstBaseline`, which rests words of different sizes on one line. A view with
            a `.width` keeps it in a room that would fill it. Words inside a wider element are `.textAlignment`'s
            ([TextAlignmentElement](TextAlignmentElement.md)).

            Some places belong to the layout around the view, and say nothing in any other:

            | In a | A child says |
            | --- | --- |
            | [Grid](../Grid.md) | `.gridRow(1)`, `.gridColumn(0)`, `.gridRowSpan(2)`, `.gridColumnSpan(2)`, counted from 0 |
            | [ZStack](../ZStack.md) | `.area(.proportional(Rect(x: 0.5, y: 0, width: 0.5, height: 1)))`, or `.absolute` in points |
            | [SplitView](../SplitView.md) | `.splitLength(.fixed(240))`, `.proportional(2)` or `.automatic` |

            Two children of a grid that name no cell are both in its first, one over the other: that is what a missing
            `.gridRow` looks like.

            ## The user's hand

            Any view hears a gesture. One that hears a tap is a button to a screen reader, so it needs words of its own:

            ```swift
            struct Photo: View {
                @State private var liked = false
                @State private var zoomed = false

                var body: some View {
                    VStack {
                        Image("photo.jpg")
                            .height(zoomed ? 240 : 120)
                            .onTapped { zoomed.toggle() }
                            .onLongPressed { liked = true }
                            .accessibilityLabel(zoomed ? "Photo, large" : "Photo")
                        Text(liked ? "Liked" : "Hold the photo to like it")
                    }
                    .spacing(8)
                }
            }
            ```

            | Hears | Handler |
            | --- | --- |
            | a tap, or several in a row | `.onTapped`, `.onTapped(count: 2)` |
            | a press held still | `.onLongPressed` |
            | a quick stroke | `.onSwiped(directions: [.left, .right])` |
            | a drag, two fingers spread or turned | `.onPanUpdated`, `.onPinchUpdated`, `.onRotationUpdated` |
            | a mouse or a pen | `.onPointerEntered`, `.onPointerExited`, `.onPointerMoved`, `.onPointerPressed`, `.onPointerReleased` |

            One view hears taps of one count: with two written the last one counts, and the log says so. A command is better a
            [Button](../Button.md), which has a look, a key and a focus of its own.

            To have the hand move the view, write no handler: `.interaction(.value($x, gesture: .translation(.horizontal)))`
            gives it a state, and `.interaction(.drag(.vertical))` the view itself. [Gestures, drag and
            drop](../../interface/gestures.md) has each of them.

            ## Drag and drop

            A view with a `.dragText` can be dragged to another view, and to another application but on Android, where a drag
            stays in its window. One with `.onDropped` takes words, or files:

            ```swift
            struct Board: View {
                @State private var done: [String] = []
                @State private var over = false

                var body: some View {
                    HStack {
                        Text("Buy milk").padding(12).dragText("Buy milk")
                        VStack {
                            Text("Done")
                            ForEach(0..<done.count) { Text(done[$0]) }
                        }
                        .padding(12)
                        .background(over ? .gold : .lightGray)
                        .onDragEntered { over = true }
                        .onDragExited { over = false }
                        .onDropped { text in
                            over = false
                            done.append(text)
                        }
                    }
                    .spacing(12)
                }
            }
            ```

            A drop is no exit, so the highlight goes in `.onDropped` too. Files are `.onDropped(files:)`, and a value of yours
            moved within the application is `.dragValue` ([drag and drop](../../interface/gestures.md#drag-and-drop)).

            ## Coming and going

            A view an `if` adds fades in, and one it takes away is gone at once. `.transition` says otherwise:

            ```swift
            struct Details: View {
                @State private var shown = false

                var body: some View {
                    VStack {
                        Button(shown ? "Less" : "More") { shown.toggle() }
                        if shown {
                            Text("The rest of the story")
                                .transition(.symmetric(.opacity.combined(with: .translation(y: 12))))
                        }
                    }
                    .spacing(8)
                }
            }
            ```

            `.transitionID(_:)` draws a view that leaves and one that comes as one: a thumbnail growing into a picture ([a
            shared presentation](../../concepts/motion-and-channels.md#a-shared-presentation)). A view that should keep its
            state while unseen is hidden by `.isVisible(false)` instead.

            ## Where it came out

            A size is known once the layout has given it. Read it into a state of your own:

            ```swift
            struct Columns: View {
                @State private var frame = Rect.zero

                var body: some View {
                    VStack {
                        Text(frame.width > 500 ? "Two columns" : "One column")
                    }
                    .samples(\.layoutFrame, into: $frame)
                }
            }
            ```

            [Frame readings](../../interface/frame-readings.md) has the other rectangles, and content built from its own size.
            What it says of the page it is on - a title, a bar, a sheet - is on [Page](../Page.md).

            ## Where platforms differ

            - Android and Windows use the system hold time even when you set `minimum:`. Windows recognizes a hold
              with the left mouse button, a finger or a pen.
            - On Android a slider, a stepper, a scroller, a list and a canvas take their own presses and tell of no long press.
            - A web view on Windows and a browser's picker keep the hand to themselves.
            """#),

        (VisualElementContract.self, #"""
            ## Find it here

            | You want | Write |
            | --- | --- |
            | a size, a least and a most | [`.width`, `.minimumWidth`, `.maximumWidth`](#its-size) |
            | it hidden, faded, turned off | [`.isVisible`, `.opacity`, `.isEnabled`](#seen-and-in-reach) |
            | the touch to go through it | [`.ignoresInput`](#seen-and-in-reach) |
            | it moved, turned, larger, over another | [`.translationX`, `.rotation`, `.scale`, `.zIndex`](#moved-without-moving-the-rest) |
            | words for a screen reader, words under the pointer | [`.accessibilityLabel`, `.tooltip`](#for-who-cannot-see-it) |
            | a ground, a style, a name for tests | [BackgroundElement](BackgroundElement.md), [StyledElement](StyledElement.md), [AutomationElement](AutomationElement.md) |
            | its place, a gesture, a transition | [View](View.md) |

            ## Its size

            Unsaid, a view fills the room its layout gives it, and is as long as what it shows along a stack. A number asks for
            a size, and a least and a most hold it:

            ```swift
            @State var width = 160.0

            VStack {
                Text("As wide as the state says")
                    .width($width)
                    .background(.lightGray)
                Text("As wide as the room, and never over 200")
                    .maximumWidth(200)
                    .background(.lightGray)
                Slider($width).minimum(80).maximum(320)
            }
            .spacing(12)
            ```

            The layout has the last word: a width it has no room for is held to the room. For words use `.minimumHeight` in
            place of `.height`, so that text the user made larger is not cut. How a size, a room and an alignment settle between
            them, and what it looks like when they do not, is [how a view gets its
            size](../../interface/layout.md#how-a-view-gets-its-size).

            ## Seen, and in reach

            | Written | Is it seen | Keeps its room | Hears the user |
            | --- | --- | --- | --- |
            | `.isVisible(false)` | no | no | no |
            | `.opacity(0)` | no | yes | on some platforms: say `.ignoresInput(true)` too |
            | `.isEnabled(false)` | dimmed | yes | no, and the touch stops at it |
            | `.ignoresInput(true)` | yes | yes | no, and the touch goes to what is behind |

            ```swift
            struct Hint: View {
                @State private var shown = true
                @State private var name = ""

                var body: some View {
                    VStack {
                        Text("A name others will see")
                            .isVisible($shown)
                        TextField($name).placeholder("Name")
                        Toggle("Show the hint", isOn: $shown)
                    }
                    .spacing(8)
                }
            }
            ```

            Showing and hiding fade by themselves, and the view keeps its state while hidden. An `if` makes and drops the view
            instead, and its state with it ([state follows
            identity](../../interface/composition-and-identity.md#state-follows-identity)). A layout that covers a page and
            should let the hand through beside its buttons says `.letsInputThrough(true)` ([LayoutElement](LayoutElement.md)).

            ## Moved, without moving the rest

            Translation, rotation and scale change how a view is drawn. Its neighbors keep their places.

            ```swift
            @State var turned = 0.0
            @State var raised = 0.0

            VStack {
                Rectangle()
                    .fill(.cornflowerBlue)
                    .width(80)
                    .height(80)
                    .rotation($turned)
                    .translationY($raised)
                Button("Play") {
                    turned += 90
                    raised = raised == 0 ? -20 : 0
                }
            }
            .spacing(32)
            .motionLaw(.spring(), for: $turned)
            .motionLaw(.none, for: $raised)
            ```

            Press **Play**. The square jumps up or down immediately and rotates with a spring.
            Both modifiers take bindings, so choose the [motion for each binding](../../concepts/motion-and-channels.md#one-binding-one-movement)
            with `for:`. If you write `.rotation(turned)` instead, the stack reads `turned` as it builds. In that case,
            put [`.motionLaw(.spring())` on the rectangle](../../concepts/motion-and-channels.md#described-property-motion).

            A view rotates and scales around its center by default. `.pivotX` and `.pivotY` set the pivot as fractions
            of the view's size. `.zIndex(1)` draws a child above siblings at zero in a grid or a `ZStack`. `.rotationX`
            and `.rotationY` tilt the view out of the screen, with a different effect on each platform.

            ### Several steps in one

            `.transform(_:)` takes a chain of steps, each done to what the steps before it made. So the order counts: turned and
            then moved, a view goes straight to the right; moved and then turned, it swings round the place it left:

            ```swift
            @State var swung = false

            VStack {
                Rectangle()
                    .fill(.tomato)
                    .width(40)
                    .height(40)
                    .transform(swung ? .translate(60, 0).rotate(45) : .rotate(45).translate(60, 0))
                Toggle("Move first, then turn", isOn: $swung)
            }
            .spacing(60)
            ```

            | Step | Does |
            | --- | --- |
            | `.translate(60, 0)` | moves across and down, in points |
            | `.rotate(45)` | turns clockwise, in degrees |
            | `.scale(1.2)`, `.scaleX(1.2)`, `.scaleY(1.2)` | sizes both ways, or one |
            | `.turn(40)`, `.tilt(40)` | draws it flat as if turned about its upright or its level axis, alike on every platform |
            | `.skew(20, 0)` | slants it; a view leaves the slant out, and a shape's `.geometryTransform` draws it |

            It stands for `.translationX`, `.translationY`, `.rotation`, `.scaleX` and `.scaleY`, so write the one or the
            others. A transform written after one of them takes its place, and the log says so.

            ## For who cannot see it

            A control says its own words and value. A picture, a color and a view made of parts need yours:

            ```swift
            struct Level: View {
                @State private var level = 2

                var body: some View {
                    HStack {
                        ForEach(1...5) { step in
                            Rectangle()
                                .fill(step <= level ? .steelBlue : .lightGray)
                                .width(12)
                                .height(24)
                        }
                    }
                    .spacing(4)
                    .accessibilityLabel("Difficulty")
                    .accessibilityRole(.adjustable)
                    .accessibilityValue("\(level) of 5")
                    .onAccessibilityAdjusted { step in level = min(5, max(1, level + (step == .increment ? 1 : -1))) }
                }
            }
            ```

            Decoration says `.accessibilityPresence(.hidden)`, a title `.accessibilityHeading(.h1)`, and `.tooltip("…")`
            explains under the pointer. [Accessibility](../../interface/accessibility.md) has the whole of it.

            ## Right to left

            Everything turns with the direction of the user's language, and you write nothing for it.
            `.layoutDirection(.rightToLeft)` is for a part that must differ, and for looking at a page the other way round
            ([right to left](../../interface/layout.md#right-to-left)).

            ## Where platforms differ

            - On Android only a layout lets the hand through with `.ignoresInput(true)`. Put a text or a control in a stack that
              says it.
            - An iPhone and an iPad show no tooltip.
            - A screen reader is told the level of a heading on Windows, GNOME and the Web; elsewhere every level is a heading.
            - Actions of your own, `.accessibilityAction`, are offered by VoiceOver and TalkBack alone. A role, a value and
              steps on a view made of parts are not told on GNOME, and steps neither on Windows nor on the Web.
            - An Android button is raised, so it is drawn over a flat neighbor whatever `.zIndex` says.
            """#),

        (LayoutElementContract.self, #"""
            ## A layout is a view too

            A [stack](../Stack.md), a [Grid](../Grid.md), a [ZStack](../ZStack.md), a [SplitView](../SplitView.md) and a
            [Layout](../Layout.md) have a [box](BorderElement.md) of their own, and say four things about their children.

            | You want | Write |
            | --- | --- |
            | what sticks out cut at the edge, or at the corners of the shape | `.clipsContent(true)` |
            | the page behind to answer beside the layout's own controls | `.letsInputThrough(true)` |
            | to know that the user is somewhere inside | `.onFocusWithinChanged` |
            | how children come onto a new place | `.layoutBodies(.onChange())` |

            ```swift
            struct Panel: View {
                @State private var title = ""
                @State private var notes = ""
                @State private var active = false

                var body: some View {
                    VStack {
                        TextField($title).placeholder("Title")
                        TextEditor($notes).height(80)
                    }
                    .spacing(8)
                    .padding(12)
                    .shape(.roundedRectangle(12))
                    .stroke(active ? .accent : .lightGray)
                    .onFocusWithinChanged { inside in active = inside }
                }
            }
            ```

            Going from one field to the other is no change: the keyboard is still inside.

            ## Over a page

            A layout lies over what is behind it and takes the touch, empty or not. A message with a button, over a map that
            should still move, lets it through:

            ```swift
            struct Overview: View {
                @State private var taps = 0
                @State private var told = true

                var body: some View {
                    ZStack {
                        Rectangle().fill(.lightGray).onTapped { taps += 1 }
                        VStack {
                            if told {
                                Button("Understood") { told = false }
                                    .alignment(horizontal: .center)
                            }
                            Text("\(taps) taps on the page behind")
                        }
                        .padding(16)
                        .letsInputThrough(true)
                    }
                    .height(200)
                }
            }
            ```

            Its empty area lets the hand through, and the button in it still answers. `.ignoresInput(true)` takes the button
            away too.

            ## Children on their way

            When a layout changes, its children travel to their new places. `.layoutBodies(.onChange(response:
            .milliseconds(320), damping: 0.8))` has them arrive on a spring, `.followsLayout()` lag behind a neighbor that
            grows, and `.none` puts them there at once; one child says its own by `.layoutBody(_:)` ([how children come onto their
            places](../../interface/layout.md#how-children-come-onto-their-places)).
            """#),

        (StackElementContract.self, #"""
            ## Gaps, and lines

            A [stack](../Stack.md) sets its children one after another with a `.spacing` between them. With `.wraps(true)` those
            that do not fit go on to another line, as tags do:

            ```swift
            @State var gap = 8.0
            let tags = ["Travel", "Work", "Family", "Recipes", "Books", "Music"]

            VStack {
                HStack {
                    ForEach(tags) { tag in
                        ZStack { Text(tag) }
                            .padding(horizontal: 12, vertical: 4)
                            .background(.lightGray)
                            .shape(.capsule)
                    }
                }
                .spacing($gap)
                .wraps(true)
                .lineSpacing(6)
                .lineAlignment(.center)
                .width(220)
                Slider($gap).maximum(24)
            }
            .spacing(16)
            ```

            | Modifier | Unless said |
            | --- | --- |
            | `.spacing` | the gap between children, and between lines too |
            | `.lineSpacing` | the lines take `.spacing` |
            | `.lineAlignment` | each line begins at the start |

            A stack wraps where it is told how long a line may be. In a scroller that scrolls the same way there is no end to
            wrap at, so everything stays on one line.

            `.spacing` is even. A gap that takes all that is left is a [Spacer](../Spacer.md), and one child kept further away
            says a `.margin`. Columns that line up from row to row are a [Grid](../Grid.md).
            """#),

        (SafeAreaElementContract.self, #"""
            ## Under the bars

            Some things lie over a page: a phone's clock and notch, the page's bars, the keyboard, an [inset](../SafeAreaInset.md)
            of yours. A page's content keeps clear of them by itself. `.ignoresSafeArea(_:)` names the edges where it runs under
            them:

            | Written | The content |
            | --- | --- |
            | nothing, or `[]` | keeps clear on every side |
            | `.all` | goes from edge to edge |
            | `.top`, `[.start, .top]` | runs under what is on those sides |
            | `.vertical`, `.horizontal` | runs under both of them |

            A list or a scroller is the ordinary case. Its rows pass under the bars as they move, and its first and last still
            stop clear, so nothing is hidden:

            ```swift
            struct Messages: View {
                @State private var opened = "Nothing open"

                var body: some View {
                    ItemsView(1...60) { Text("Message \($0)").padding(12) }
                        .onItemActivated { opened = "Message \($0)" }
                        .ignoresSafeArea(.all)
                        .safeAreaInset(edge: .bottom) {
                            Text(opened).padding(12)
                        }
                }
            }
            ```

            For one color behind the whole page write no edge at all: `.pageBackground(.steelBlue)` is under the bars already,
            and the words stay where they were ([Page](../Page.md)). A colored header up to the top edge, and the order in which
            bars and insets are, is [a page's safe area](../../interface/layout.md#a-pages-safe-area).

            ## What goes wrong

            - Written on a view further in, it changes nothing: only the page's own content, or the view an inset is written on,
              has something standing over it.
            - Written after `.safeAreaInset`, it does not compile: the inset answers a plain view. Write it first, as above.
            - Words gone under the clock are a layout with `.all` and no padding.
            - A gap between the rows and the bar is a scroller that does not say `.ignoresSafeArea`.

            How rows look as they pass under a bar is a [ScrollEdge](../ScrollEdge.md). On a desktop little is over a page,
            so try it on a phone. From a state, `.ignoresSafeArea($edges)`, it changes with no view built again.
            """#),

        (DividedElementContract.self, #"""
            ## The line between panels

            A [SplitView](../SplitView.md) puts a divider between its panels, which the user drags. `.dividerLook(_:)` says how
            it looks, and `.dividerThickness(_:)` how much room it takes and how wide it is to grab:

            | Look | Drawn |
            | --- | --- |
            | `.line`, unless said | the platform's line, always |
            | `.capsule` | a short bar in the middle, while the pointer is over the split |
            | `.dots` | three dots in the middle, while the pointer is over the split |

            ```swift
            @State var look = SplitDividerLook.dots

            VStack {
                Picker(SplitDividerLook.allCases, selection: $look).kind(.segmented)
                SplitView(.horizontal) {
                    Text("Folders").minimumWidth(80)
                    Text("Messages")
                }
                .dividerLook(look)
                .dividerThickness(10)
                .height(120)
            }
            .spacing(12)
            ```

            Each lights in the accent under the pointer and while it is dragged. Dots and a capsule show only then, so where the
            split is not plain to see keep the line. A finger needs more than a mouse: 10 or more on a phone or a tablet.

            A drawing of your own is `.divider { … }` ([SplitDivider](../SplitDivider.md)), and it wins over the look.
            """#),
    ]
}
