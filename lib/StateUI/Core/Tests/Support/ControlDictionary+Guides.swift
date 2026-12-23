// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// How an application uses an element, start to end, on the pages of the elements that offer more than one example shows:
    /// Markdown under the example, its own headings from the second level down, each Swift block self-contained.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let guides: [(contract: any ElementContract.Type, text: String)] = [
        (PickerContract.self, #"""
            ## The values and the selection

            A picker takes a list of values and the state holding the one selected. A value is the application's own - a case of
            an enum, a model, a `String` - and needs only to be `Equatable`. The selection is that value and not its place, so
            the list can change its order, gain values and lose others, and the selection stays what it was:

            ```swift
            enum Span: String, CaseIterable { case day = "Day", week = "Week", month = "Month" }

            @State var span = Span.week

            Picker(Span.allCases, selection: $span) { $0.rawValue }
            ```

            Where nothing may be selected, the state is optional, and the placeholder shows while it is nil:

            ```swift
            @State var plan: String? = nil

            VStack {
                Picker(["Free", "Team", "Business"], selection: $plan)
                    .placeholder("Choose a plan")
                Button("Clear") { plan = nil }
            }
            ```

            Writing the state selects in the picker, and choosing in the picker writes the state. A value the list does not hold
            shows as nothing selected, and the state keeps it.

            ## What each value shows

            The closure after the selection says how a value shows. It answers one of three:

            | It answers | The value shows | Write it for |
            | --- | --- | --- |
            | a `String` | those words | a list of words; left out, each value's description |
            | a `Label` | its picture beside its words | a value with a picture |
            | a `Text` | its words | a value with no picture among others that have one |

            ```swift
            enum Place: CaseIterable { case home, search, anywhere }

            @State var place = Place.home

            Picker(Place.allCases, selection: $place) { place in
                switch place {
                case .home: Label("Home", icon: .home)
                case .search: Label("Search", icon: "magnifier.png")
                case .anywhere: Text("Anywhere")
                }
            }
            ```

            The closure is a `PickerLabelBuilder`: a `switch` or an `if/else` answering exactly one `Label` or `Text` for each
            value. A value left without one, two of them, or another control does not compile. A value that knows how it shows
            can say so itself:

            ```swift
            enum Shelf: CaseIterable {
                case books, films

                @PickerLabelBuilder @MainActor var label: Label {
                    switch self {
                    case .books: Label("Books", icon: .star)
                    case .films: Label("Films", icon: .play)
                    }
                }
            }

            @State var shelf = Shelf.books

            Picker(Shelf.allCases, selection: $shelf) { $0.label }
            ```

            The picker takes the words and the picture and shows them its own way: a font, a color or a size written on the
            label is left out, and the log says so. Words from a state, `Label($name, icon: .person)`, follow it.

            The picture stands where the platform's control puts one in that form: over a tab's words on a phone, before the
            words everywhere else. `.iconSide(_:)` on the label asks for another side, held wherever the control lets an
            application choose it:

            ```swift
            enum Step: CaseIterable { case back, forward }

            @State var step = Step.back

            Picker(Step.allCases, selection: $step) { step in
                Label("\(step)", icon: step == .back ? .back : .forward).iconSide(.end)
            }
            .kind(.radio)
            ```

            `.shows(_:)` asks for one of the two. Words out of sight still name the value to a screen reader, and a value with no
            picture shows its words whatever is asked for:

            ```swift
            enum Side: CaseIterable { case back, forward }

            @State var side = Side.back

            Picker(Side.allCases, selection: $side) { side in
                Label("\(side)", icon: side == .back ? .back : .forward)
            }
            .kind(.segmented)
            .shows(.iconOnly)
            ```

            ## The form

            `.kind(_:)` says how the values are offered. The values, the selection and the events are the same in each, so the
            form can change without the rest:

            | Kind | Looks as | Choose it for |
            | --- | --- | --- |
            | `.menu`, unless said | a field that opens a list | many values, or little room |
            | `.segmented` | a row of joined segments | two to five short values, all in sight |
            | `.radio` | a radio button for each, one under another | a few values with longer words, as in a form |
            | `.tabBar` | the platform's bar of tabs, standing by itself | switching what a page shows |

            ```swift
            enum Size: String, CaseIterable { case small = "Small", medium = "Medium", large = "Large" }

            @State var size = Size.medium

            VStack {
                Picker(Size.allCases, selection: $size) { $0.rawValue }
                Picker(Size.allCases, selection: $size) { $0.rawValue }.kind(.segmented)
                Picker(Size.allCases, selection: $size) { $0.rawValue }.kind(.radio)
                Picker(Size.allCases, selection: $size) { $0.rawValue }.kind(.tabBar)
            }
            .spacing(16)
            ```

            Every form stands in any layout. Several pickers of one state follow one another. Another kind makes the control anew, as each is another control.

            ## A bar of tabs over a page

            At a page's foot, over rows that run under it, a picker of the kind `.tabBar` is an inset of the scroller, which
            keeps the last row clear of the bar:

            ```swift
            enum Shelf: String, CaseIterable { case books = "Books", films = "Films" }

            struct Library: View {
                @State private var shelf = Shelf.books

                var body: some View {
                    ItemsView(1...60) { Text("\(shelf.rawValue) \($0)") }
                        .ignoresSafeArea(.bottom)
                        .safeAreaInset(edge: .bottom) {
                            Picker(Shelf.allCases, selection: $shelf) { shelf in
                                Label(shelf.rawValue, icon: shelf == .books ? .star : .play)
                            }
                            .kind(.tabBar)
                            .margin(horizontal: 16, vertical: 8)
                        }
                }
            }
            ```

            On an iPhone and a Mac it floats on the system's glass, elsewhere on the platform's ground of what floats. It selects
            a value and shows no page of its own: the page around it reads the state. Where each tab is a page, kept as the user
            left it and with a navigation of its own, the arrangement is a [TabView](TabView.md).

            ## Hearing the user

            The state is written before `.onSelectionChanged` runs, so its handler reads the value there. It hears the user's
            choice alone: a write of the application's, and a choice of the value already selected, are heard by none.

            ```swift
            @State var size = "Medium"
            @State var limited = true
            @State var changes = 0

            Picker(["Small", "Medium", "Large"], selection: $size)
                .onSelectionChanged {
                    if limited, size == "Large" { size = "Medium" }
                    changes += 1
                }
            ```

            A handler that puts another value back is followed at once. One that awaits says with `policy:` what a choice does
            while an earlier one is still handled:

            ```swift
            @State var city = "Warsaw"
            @State var forecast = ""

            VStack {
                Picker(["Warsaw", "Gdynia"], selection: $city)
                    .onSelectionChanged(policy: .cancelPrevious) {
                        try await Task.sleep(for: .milliseconds(300))
                        forecast = "Sunny in \(city)"
                    }
                Text(forecast)
            }
            ```

            ## Opening the list

            A menu's list opens by the user's press. `.isOpen(_:)` opens it from the application and follows the user closing it;
            `.onOpened` and `.onClosed` hear the user alone. Not every platform lets an application open the list, so a button
            that does stands only where it can:

            ```swift
            struct SizeField: View {
                @Environment(\.device) private var device
                @State private var size: String? = nil
                @State private var showing = false

                var body: some View {
                    VStack {
                        Picker(["Small", "Medium", "Large"], selection: $size)
                            .placeholder("Size")
                            .isOpen($showing)
                        if device.honors(PopupElementContract.isOpen, on: PickerContract.self) {
                            Button("Choose a size") { showing = true }
                        }
                    }
                }
            }
            ```

            Segments, radio buttons and tabs have no list: `.isOpen` asks nothing of them.

            ## In a menu and on a bar

            The same `Picker` stands in a menu, where its values are a group of entries with the selected one checked, and on a
            bar, where it is a button showing the selected value and opening the list. Its form and its look are the menu's and
            the bar's there, and Android's and GNOME's menus show words alone:

            ```swift
            enum Order: String, CaseIterable { case name = "Name", date = "Date" }

            struct Files: View {
                @State private var order = Order.name

                var body: some View {
                    Text("Sorted by \(order.rawValue)")
                        .toolbar {
                            Picker(Order.allCases, selection: $order) { $0.rawValue }
                                .accessibilityLabel("Sort by")
                        }
                        .contextMenu {
                            Picker(Order.allCases, selection: $order) { $0.rawValue }
                        }
                }
            }
            ```

            ## Its look and its name

            A picker draws the platform's control. `.tint`, `.textColor`, `.font` and `.textAlignment` dress it where the
            platform's control takes them, and `.isEnabled(false)` turns it off. A style dresses every picker, or every picker of
            one kind:

            ```swift
            @MainActor
            enum FormStyles {
                static var sheet: StyleSheet {
                    StyleSheet {
                        Style<Picker>()
                            .font(.size(15))

                        Style<Picker>(kind: .segmented)
                            .tint(.cornflowerBlue)
                    }
                }
            }
            ```

            A picker carries no caption of its own. Words beside it say what it chooses, and `.accessibilityLabel` says it to a
            screen reader:

            ```swift
            @State var size = "Medium"

            HStack {
                Text("Size")
                Picker(["Small", "Medium", "Large"], selection: $size)
                    .accessibilityLabel("Size")
            }
            .spacing(12)
            ```

            ## Where platforms differ

            - An iPhone's and an iPad's segment holds words or a picture, never both: asked for both, it shows the words. They
              have no radio button, so `.radio` is a column of marked rows, and an application cannot open the list.
            - The control places the picture itself, whatever side the label asks for, in a segment and a tab of Apple's and of
              Windows'. A Mac's field is one line tall, so a picture asked over its words or under them stands before them.
            - Android has no segmented control: `.segmented` is a row of radio buttons, one under another where the row does not
              fit. An application can open the list there and only the user closes it. A menu there shows words alone.
            - GNOME's menus show words alone too. GTK's field has no words for nothing selected, takes no tint, and says nothing of its list opening and closing.
            - A browser's list holds words alone, opens at the user's press alone, and says nothing of either.

            The tables below say it member by member.
            """#),
    ]

    /// The guide of `element`'s page and the heading of what follows it; nothing where it has none.
    static func guideBlock(of element: any ElementContract.Type) -> [String] {
        guard let guide = guides.first(where: { $0.contract == element }) else { return [] }
        return [guide.text, "", "## On each host", ""]
    }
}
