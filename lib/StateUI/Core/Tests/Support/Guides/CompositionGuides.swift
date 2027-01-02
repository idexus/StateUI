// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension ControlDictionary {
    /// The pages of the views StateUI composes of others.
    /// Design: docs/design/contracts/dictionary.md#a-view-with-no-contract
    static let compositions: [Composition] = [
        (name: "Label", words: "Text with an optional icon. Use a label on its own or inside a button, toggle, link, menu or picker.", guide: #"""
            ```swift
            @State var status = "Synced"

            VStack {
                Label("Home", icon: .home)
                Label($status, icon: .refresh)
            }
            .spacing(8)
            ```

            ## Choosing an icon

            Pass a string or a binding for the text. The `icon:` argument is required. Use a platform icon such as
            `.home`, an [image file](Image.md) such as `"inbox.png"`, or `nil` for text alone.

            ```swift
            struct Folder {
                let name: String
                let icon: ImageSource?
            }

            let folders = [Folder(name: "Inbox", icon: .mail), Folder(name: "Archive", icon: nil)]

            VStack {
                ForEach(folders, id: \.name) { folder in
                    Label(folder.name, icon: folder.icon)
                }
            }
            .spacing(8)
            ```

            Notice how **Archive** leaves no gap for an icon. If every row has text alone, use [Text](Text.md).
            A screen reader reads the words and skips the icon.

            ## Where the picture stands

            ```swift
            HStack {
                Label("Photos", icon: "photos.png").iconSide(.top).iconSize(28)
                Label("Next", icon: .forward).iconSide(.end).iconSpacing(12)
                Label("Low battery", icon: .warning).textColor(.firebrick).font(.headline)
            }
            .spacing(24)
            ```

            `.iconSide` is `.automatic` unless said, before the words, or `.start`, `.end`, `.top` or `.bottom` of them.
            `.iconSize` is the square the picture is fitted in: give it to pictures from files, which otherwise show at their
            own pixels. An icon of the platform's takes the color of the words, and a picture of yours keeps its own.

            Among views a label fills the width it is given, as every view does. `.alignment(horizontal: .start)` keeps it as
            wide as the two are, which matters under a `.background`.

            ## In a control

            A button, a toggle, a link, a menu and a picker take a label and show its words and its picture as the platform's
            own. The same control then goes on a page, in a menu and on a bar:

            ```swift
            struct Actions: View {
                @State private var favorite = false
                @State private var saves = 0

                private var save: Button {
                    Button {
                        saves += 1
                    } label: {
                        Label("Save", icon: .save)
                    }
                }

                var body: some View {
                    VStack {
                        save
                        Toggle(isOn: $favorite) { Label("Favorite", icon: .star) }
                            .kind(.button)
                        Link(address: "https://example.com/docs") {
                            Label("Documentation", icon: .link).iconSide(.end)
                        }
                        Text("Saved \(saves) times")
                    }
                    .spacing(8)
                    .toolbar { save }
                    .contextMenu { save }
                }
            }
            ```

            There the label is no view of its own. Its words, their font and color, the picture and its place become the
            control's, and what is written on the control wins over them. A padding, a background or a gesture belongs on the
            control. Written on the label it is left out, and the log says so: `A Button's label is its words, their look and
            its picture: padding written on it was left out. Write it on the Button`.

            | You want | Write |
            | --- | --- |
            | the picture alone, the words still read aloud | `.shows(.iconOnly)` on the control ([TextAndIconElement](tiers/TextAndIconElement.md)) |
            | another picture while a toggle is off | `Label("Lock", icon: locked ? .lock : .unlock)` in its `label:` |
            | one size for the icons of every button | `Style<Button>().iconSize(18)` ([IconPlacementElement](tiers/IconPlacementElement.md)) |
            | a card with two lines in a button | `content:` ([ControlContent](ControlContent.md)) |

            On a page's bar a label is words nobody presses ([ToolbarLabel](ToolbarLabel.md)). A `Style<Label>` is for a bar
            alone: among views write the font and the color on the label.
            """#),

        (name: "Link", words: "Words that open an address - a page, a mail, a call - in the application the system gives it.",
         guide: #"""
            ```swift
            VStack {
                Link("Terms of use", address: "https://www.swift.org/legal")
                Link("Write to us", address: "mailto:hello@example.com")
            }
            .spacing(8)
            ```

            ## An address with its scheme

            | Address | Opens |
            | --- | --- |
            | `https://www.swift.org` | the browser |
            | `mailto:hello@example.com` | a new mail |
            | `tel:+48123456789` | the telephone |

            An address with no scheme, `www.swift.org`, opens nothing on any platform, and neither does one no application
            takes. The link looks the same, so press each one once.

            StateUI opens the address by itself. `.onClicked` hears what else the click means, afterward. Words and address may
            each come from a state:

            ```swift
            @State var version = "6.2"
            @State var address = "https://www.swift.org/blog/"
            @State var opened = 0

            VStack {
                Link("What is new in \(version)", address: $address)
                    .onClicked { opened += 1 }
                Text("Opened \(opened) times")
            }
            .spacing(8)
            ```

            | You want | Write |
            | --- | --- |
            | an action of the application's | a [Button](Button.md) |
            | to open an address at the end of some work | `try await application.launch(address)`, which answers whether it opened ([files and links](../interface/asking-the-platform.md#files-and-links)) |
            | to go to another page of the application | the path of a [NavigationStack](NavigationStack.md) |
            | to hear a link that opens your application | `.onLinkOpened` ([OpenedLinkElement](tiers/OpenedLinkElement.md)) |
            | the page inside the application | a [WebView](WebView.md) |

            ## With a picture, in a menu, on a bar

            A `Label` in place of the words gives it a picture, and `content:` a card of yours that opens the address
            ([ControlContent](ControlContent.md)). In a menu and on a bar the same link is a command that opens it:

            ```swift
            struct Help: View {
                private var documentation: Link {
                    Link(address: "https://www.swift.org/documentation") {
                        Label("Documentation", icon: .link)
                    }
                }

                var body: some View {
                    VStack {
                        documentation
                        Link("Release notes", address: "https://www.swift.org/blog") {
                            HStack {
                                Text("Release notes").textDecorations(.underline)
                                Image(.forward)
                            }
                            .spacing(4)
                        }
                    }
                    .spacing(8)
                    .toolbar { documentation }
                }
            }
            ```

            ## Its look

            Unsaid it is the platform's own link, in its link color and as wide as its words. It takes a `.font`, a
            `.textColor`, a `.keyboardShortcut`, and a box as a button does - `.padding`, `.background`, `.shape`, `.stroke`. A
            button's `.role` and `.menu` it does not take, and the compiler says so.

            How a thing looks and what it does are two choices. A link can look like a button, and a button like a link, each by
            a style of the application's:

            ```swift
            extension StyleKey where Target == Link {
                static let boxed = StyleKey("Boxed")
            }

            extension StyleKey where Target == Button {
                static let wordsAlone = StyleKey("WordsAlone")
            }

            @MainActor
            enum LinkStyles {
                static var sheet: StyleSheet {
                    StyleSheet {
                        Style<Link>(.boxed)
                            .background(.steelBlue)
                            .textColor(.white)
                            .shape(.capsule)
                            .padding(horizontal: 14, vertical: 6)
                        Style<Button>(.wordsAlone)
                            .background(.transparent)
                            .lineWidth(0)
                            .padding(0)
                            .textColor(.accent)
                            .controlState(.disabled) { $0.opacity(0.4) }
                    }
                }
            }

            struct Account: View {
                @State private var resets = 0

                var body: some View {
                    VStack {
                        Link("Open the forum", address: "https://forums.swift.org")
                            .style(.boxed)
                        Button("Forgot password?") { resets += 1 }
                            .style(.wordsAlone)
                            .alignment(horizontal: .start)
                    }
                    .spacing(8)
                }
            }
            ```

            The application [installs the sheet](../interface/styles-and-drawing.md#style-sheets) once, `application.styles =
            LinkStyles.sheet`. `Style<Link>()`, with no key, dresses every link.

            ## Where platforms differ

            - On the Web it is a link of the page's: the browser shows its address, copies it and opens it in a new tab.
            - A screen reader calls it a link where the platform has the word, which Android has not.
            """#),

        (name: "PositionDots", words: "A row of dots that says how many there are and which one is current: under a run of "
            + "cards, over the steps of a short sequence.", guide: #"""
            ```swift
            @State var step = 0

            VStack {
                PositionDots(count: 4, position: step)
                    .currentDotColor(.cornflowerBlue)
                Button("Next") { step = (step + 1) % 4 }
            }
            .spacing(12)
            ```

            ## How many, and which

            Both are what it is made of, each a value or a state. Positions count from 0, so the last of four is 3. The dots
            show where the user is and hear nothing: a tap on them goes nowhere.

            Handed the state a [CarouselView](CarouselView.md) writes, they follow the swipe:

            ```swift
            struct Tour: View {
                private let pages = ["Write", "Share", "Find"]
                @State private var shown = 0

                var body: some View {
                    Grid {
                        CarouselView(pages) { page in
                            ZStack { Text(page).alignment(horizontal: .center, vertical: .center) }
                                .background(.lightGray)
                                .shape(.roundedRectangle(12))
                        }
                        .layout(.row)
                        .position($shown)
                        PositionDots(count: pages.count, position: $shown)
                            .margin(12)
                            .gridRow(1)
                    }
                    .rows(.fill, .automatic)
                }
            }
            ```

            ## Marks of your own

            Given the items and a closure it shows a mark for each, the current one whole and the others faded:

            ```swift
            @State var shown = 1
            let moods: [ImageSource] = [.heart, .star, .home]

            VStack {
                PositionDots(moods, position: shown) { mood in
                    Image(mood).width(20).height(20)
                }
                .spacing(10)
                Button("Next") { shown = (shown + 1) % moods.count }
            }
            .spacing(12)
            ```

            ## Its look

            | Modifier | Unless said |
            | --- | --- |
            | `.dotColor`, `.currentDotColor` | gray, and nearly the color of words, in both themes |
            | `.dotSize` | 7 points |
            | `.spacing` | as much as a dot |
            | `.dotShape`, a `DotShape` | `.circle`; the other is `.square` |
            | `.maximumVisible` | all of them; with a limit, the current one stays among those shown |
            | `.hidesForSingleItem` | true: a row of one is not shown |

            Each takes a value or a state. It takes no `Style`: a look used twice is a view of yours that returns the dots
            dressed. A row that is not there has one item or none. `.hidesForSingleItem(false)` shows the one.

            It says nothing to a screen reader of where the user is. Say it on the view the dots belong to:
            `.accessibilityValue("Page \(shown + 1) of \(pages.count)")`.

            More than a dozen steps are a [ProgressBar](ProgressBar.md), and steps the user may choose a [Picker](Picker.md) of
            the kind `.segmented`.
            """#),

        (name: "CarouselView", words: "Cards the hand turns, with one in front: a wheel, a fan, a row or a deck.",
         guide: #"""
            ```swift
            struct Albums: View {
                private let albums = ["Blue", "Horses", "Kind of Blue", "Pet Sounds"]
                @State private var shown = 0
                @State private var opened = "Tap the card in front"

                var body: some View {
                    Grid {
                        CarouselView(albums) { album in
                            ZStack { Text(album).alignment(horizontal: .center, vertical: .center) }
                                .background(.gold)
                                .shape(.roundedRectangle(14))
                        }
                        .layout(.fan)
                        .position($shown)
                        .onItemActivated { album in opened = album }

                        Text("\(opened), card \(shown + 1) of \(albums.count)")
                            .alignment(horizontal: .center)
                            .gridRow(1)
                    }
                    .rows(.fill, .automatic)
                }
            }
            ```

            ## The cards

            Each item makes one card, and is known by itself. Where two items may be equal, or an item is not `Hashable`, name
            what tells them apart: `CarouselView(chapters, id: \.number) { … }`.

            Give the carousel a room that ends: a `.fill` row of a [Grid](Grid.md), as above, or a `.height`. The cards are
            fitted to it, each at most half its width. `.itemSize(width: 200, height: 280)` says their proportions, 176 by 248
            unless said.

            ## The shapes

            | `.layout(_:)`, a `CarouselLayout` | The cards |
            | --- | --- |
            | `.wheel`, unless said | the one in front faces the user, the rest turn away behind it |
            | `.fan` | a hand of cards, the middle one tallest |
            | `.row` | side by side, the middle one largest: a strip to run along |
            | `.deck` | a pile, swiped a card at a time, each tucked under the next |

            Another shape in a state, `.layout(fanned ? .fan : .row)`, moves the same cards to their new places.

            ## Which one is in front

            `.position($shown)` holds the place of the card in front, counted from 0. A swipe writes it, and writing it moves
            the run there. It stops at the first card and the last. Leave it out where nothing else needs to know.

            | Handler | Runs | Is given |
            | --- | --- | --- |
            | `.onPositionChanged` | when another card comes to the front, by a swipe or by your write | its place |
            | `.onItemActivated` | when the user taps or clicks the card in front, once for a double-click | its identity |

            A tap on a card further back opens nothing. When items go away the state may still point past the last one, so hold
            it to the count before you use it as an index.

            ## Cards with a little weight

            The cards go as one piece, each straight to its place. Give them a body and they swing: each lags behind its
            place as the hand turns the run, passes it a little where a throw ends, and comes back:

            ```swift
            struct Places: View {
                private let places = ["Mural", "Nebula", "Ridge", "Bloom", "Dune"]
                @State private var front = 2

                var body: some View {
                    VStack {
                        CarouselView(places) { place in
                            ZStack { Text(place).alignment(horizontal: .center, vertical: .center) }
                                .background(.gold)
                                .shape(.roundedRectangle(14))
                        }
                        .itemSize(width: 300, height: 220)
                        .layout(.fan)
                        .position($front)
                        .release(.projected(.spring(response: .milliseconds(500), damping: 0.8)))
                        .layoutBodies(.followsLayout(response: .milliseconds(380), damping: 0.62))
                        .height(260)

                        PositionDots(count: places.count, position: $front)
                        Text("\(places[front]) is in front")
                        Button("Next") { front = min(front + 1, places.count - 1) }
                    }
                    .spacing(12)
                }
            }
            ```

            | Say | And it decides |
            | --- | --- |
            | `.release(_:)` | where a throw ends, and how the run gets there |
            | `.layoutBodies(.followsLayout(response:damping:))` | how far each card falls behind its place, `response`, and how much it swings, `damping`: at 1 it stops at its place, under 1 it passes it and comes back |

            Throw the cards, then press **Next**: both end with the same swing, and the words name the card in front at once.

            ## Depth, and the hand

            ```swift
            struct Covers: View {
                private let covers = ["One", "Two", "Three", "Four", "Five"]
                @State private var locked = false

                var body: some View {
                    VStack {
                        CarouselView(covers) { cover in
                            ZStack { Text(cover).alignment(horizontal: .center, vertical: .center) }
                                .background(.steelBlue)
                                .shape(.roundedRectangle(14))
                        }
                        .shade(amount: 0.6) {
                            Rectangle().fill(.black).cornerRadius(14)
                        }
                        .isSwipeEnabled(!locked)
                        .release(.projected(.spring(response: .milliseconds(500), damping: 0.8)))
                        .emptyView { Text("No covers yet") }
                        .height(280)
                        Toggle("Locked", isOn: $locked)
                    }
                    .spacing(12)
                }
            }
            ```

            - Cards at the back fade, and what is behind them shows through. `.shade` darkens them, and they fade a quarter as
              much: give it the corners of the card. `.fade(0)` beside it turns the fading off, so nothing shows through.
            - `.release(_:)` says how the run goes on once the hand lets go ([letting
              go](../interface/gestures.md#the-hand-moving-a-state)).
            - `.isSwipeEnabled(false)` stops the hand and not your writes to the position.

            Dots under it are [PositionDots](PositionDots.md) of the same state. Rows of data are an [ItemsView](ItemsView.md),
            pages of an application a [TabView](TabView.md), and a shape none of the four has a [Layout](Layout.md).
            """#),
    ]
}
