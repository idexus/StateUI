// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of the picker.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let pickerGuide: [Guide] = [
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

            The closure after the selection, `label:`, is handed a value and says how it shows: a `String` for words alone, or a
            [Label](Label.md) for words with a picture, one of the two for the whole list. Left out, each value shows its description.

            ```swift
            enum Place: CaseIterable { case home, search, anywhere }

            @State var place = Place.home

            Picker(Place.allCases, selection: $place) { place in
                switch place {
                case .home: Label("Home", icon: .home)
                case .search: Label("Search", icon: .search)
                case .anywhere: Label("Anywhere", icon: nil)
                }
            }
            .kind(.segmented)
            .shows(.iconOnly)
            ```

            `.shows(_:)` asks for the picture or the words alone; words out of sight still name the value to a screen reader, and a
            value with no picture shows its words. The picture stands where the platform's control puts it, or on the side
            `.iconSide(.end)` on the label asks for. Words from a state, `Label($name, icon: .person)`, follow it. A font or a color
            written on the label is left out: the picker dresses its words itself.

            ## The form

            `.kind(_:)` says how the values are offered. The values, the selection and the events are the same in each:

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
            }
            .spacing(16)
            ```

            Several pickers of one state follow one another. Another kind makes the control anew, as each is another control.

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

            It selects a value and shows no page of its own: the page around it reads the state. Where each tab is a page, kept as
            the user left it and with a navigation of its own, the arrangement is a [TabView](TabView.md).

            ## Hearing the user

            The state is written before `.onSelectionChanged` runs, so its handler reads the value there. It hears the user's
            choice alone: a write of the application's, and a choice of the value already selected, are heard by none. One that
            awaits says with `policy:` what a choice does while an earlier one is still handled:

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

            A handler that puts another value back is followed at once. Of two equal values the first is the one shown, and choosing the
            other says nothing.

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

            ## In a menu and on a bar

            The same `Picker` stands in a menu, where its values are a group of entries with the selected one checked, and on a
            bar, where it is a button showing the selected value and opening the list. Its form and its look are the menu's and
            the bar's there:

            ```swift
            enum Order: String, CaseIterable { case name = "Name", date = "Date" }

            struct Files: View {
                @State private var order = Order.name

                var body: some View {
                    Text("Sorted by \(order.rawValue)")
                        .toolbar {
                            Picker(Order.allCases, selection: $order) { $0.rawValue }
                        }
                        .contextMenu {
                            Picker(Order.allCases, selection: $order) { $0.rawValue }
                        }
                }
            }
            ```

            ## Its look and its name

            `.tint`, `.textColor`, `.font` and `.textAlignment` dress it where the platform's control takes them, and
            `.isEnabled(false)` turns it off. A style dresses every picker, or every picker of one kind:

            ```swift
            @MainActor
            enum FormStyles {
                static var sheet: StyleSheet {
                    StyleSheet {
                        Style<Picker>().tint(.steelBlue)
                        Style<Picker>(kind: .segmented).font(.weight(.semibold))
                    }
                }
            }
            ```

            A picker beside words of its own says nothing of them to a screen reader. Name it:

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
              fit. An application can open the list there and only the user closes it.
            - Android's and GNOME's menus show words alone. GTK's field has no words for nothing selected, takes no tint, and says
              nothing of its list opening and closing.
            - A browser's list holds words alone, opens at the user's press alone, and says nothing of either.
            """#),
    ]
}
