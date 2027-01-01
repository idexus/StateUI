// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of words, pictures, web pages and maps.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let textGuides: [Guide] = [
        (TextContract.self, #"""
            ## Words

            Use `Text($status)` when you already have the exact string to display. Read `status` when you need to build a
            different string, as in `Text("Sync status: \(status)")`.

            ```swift
            @State var status = "Offline"

            VStack {
                Text($status)
                Button("Connect") { status = "Connected" }
            }
            ```

            Press **Connect**. The binding updates the text directly. Change the line to `Text("Sync status: \(status)")`
            and the stack runs its content closure again to build the new string.
            [Choosing how a view updates](../concepts/state-and-reactivity.md#selecting-a-reactive-path) explains the difference.

            ## Their look

            `.font` says what the words are by a role, and any part of it more exactly ([FontElement](tiers/FontElement.md)). A role
            follows the user's text size:

            ```swift
            VStack {
                Text("Inbox").font(.title)
                Text("Today").font(.headline)
                Text("Sent from the Mac").font(.caption).textColor(.gray)
                Text("let total = 3").font(.monospaced.size(13))
                Text("59 s left").font(.attributes(.monospacedDigits))
            }
            .spacing(4)
            ```

            `.textDecorations(.underline)`, `.letterSpacing(2)`, `.lineHeight(1.4)` and `.textCase(.uppercase)` say the rest; the text
            stays as you wrote it, whatever case it is drawn in.

            ## Long words

            A text wraps in the width it is given. `.maximumLines(2)` stops it after two lines and ends it with an ellipsis. A
            truncating `.lineBreak` keeps one line, whatever `.maximumLines` says, and cuts it at the head, the middle or the tail:

            ```swift
            VStack {
                Text("A long description that takes two lines and no more, however much there is to say about it.")
                    .maximumLines(2)
                Text("/Users/me/Documents/Projects/Report.pdf")
                    .lineBreak(.middleTruncation)
            }
            .width(220)
            .spacing(8)
            ```

            `.textAlignment(horizontal: .center)` places the lines in the text's own room, and `.alignment(horizontal: .center)` the
            text in its layout's. In a row, `.alignment(vertical: .firstBaseline)` rests words of different sizes on one line.

            ## Runs of their own look

            A text made of `TextSpan`s gives each run a color, a font or a ground:

            ```swift
            @State var name = "Report"

            Text {
                TextSpan("Saved ")
                TextSpan($name).font(.weight(.semibold))
                TextSpan(" just now").textColor(.gray)
            }
            ```

            Runs from data go in as an array, `words.map { TextSpan($0) }`.

            ## Words to copy or to press

            `.isSelectable(true)` lets the user select and copy: an address, an order's number. Words that open an address are a
            [Link](Link.md), words that act a [Button](Button.md):

            ```swift
            VStack {
                Text("Order 7F3K-92QX").isSelectable(true)
                Link("Track the parcel", address: "https://example.com/track")
            }
            ```

            Words with a picture beside them are a [Label](Label.md); words the user edits a [TextField](TextField.md).

            ## In a menu and on a bar

            A `Text` in a menu heads the entries after it, and on a bar it is words nobody presses ([MenuHeading](MenuHeading.md),
            [ToolbarLabel](ToolbarLabel.md)).

            ## Where platforms differ

            - A Mac has no text size of the user's to follow, so a role keeps its size there.
            """#),

        (TextSpanContract.self, #"""
            ## A run

            A span is one run of a [Text](Text.md) with a look of its own. It is no view: it is in a text's closure and nowhere
            else, and takes a font, a color, a ground, `letterSpacing` and `textDecorations`.

            ```swift
            Text {
                TextSpan("Now ")
                TextSpan("15 €").font(.weight(.bold)).textColor(.firebrick)
                TextSpan(" was 20 €").textDecorations(.strikethrough)
            }
            ```

            What the text says applies to every run, and a run's own word wins over it:

            ```swift
            Text {
                TextSpan("Press ")
                TextSpan("Save").font(.monospaced)
                TextSpan(" to keep the changes")
            }
            .font(.size(15))
            .textColor(.gray)
            ```

            ## From a state, from data

            A run's words may come from a state, and a write changes that run alone. Runs made of a list go in as an array:

            ```swift
            struct Token {
                let text: String
                let isKeyword: Bool
            }

            @State var count = "3"
            let tokens = [Token(text: "let ", isKeyword: true), Token(text: "total", isKeyword: false)]

            VStack {
                Text {
                    TextSpan("Unread: ")
                    TextSpan($count).font(.weight(.semibold))
                }
                Text {
                    tokens.map { TextSpan($0.text).textColor($0.isKeyword ? .purple : .black) }
                }
            }
            ```

            ## Where platforms differ

            - Android spaces the letters of a whole text, never of one run.
            """#),

        (ImageContract.self, #"""
            ## Which picture

            | Written | Shows |
            | --- | --- |
            | `Image("avatar.png")` | a file of the application's `Resources/Images`; `avatar_dark.png` beside it is drawn in the dark theme |
            | `Image(.share)` | the platform's own icon for that meaning, in the color of what holds it |
            | `Image(.bytes(data))` | a PNG or a JPEG the application downloaded or made |

            ```swift
            HStack {
                Image("avatar.png").width(48).height(48)
                Image(.star).tint(.orange)
            }
            .spacing(12)
            ```

            A vector picture is asked for as a PNG: `logo.svg` in the folder is `Image("logo.png")`.

            The icons are a closed set, so each platform draws its own: \#(iconNames). `ImageSource.platformIcons` is all of them
            in one array, for a page that lets the user choose one.

            `source.isEmpty` says that a file name or the bytes are empty, for a picture that may not be there yet. It does not
            say whether a named file exists.

            ## In its room

            `.contentMode` says how the picture fills the room it has:

            | Mode | The picture |
            | --- | --- |
            | `.fit` | whole, as large as fits |
            | `.fill` | covers the room, cut where it is too long |
            | `.stretch` | pulled to the room's shape |
            | `.center` | at its own size, in the middle |

            ```swift
            Image("landscape.jpg")
                .contentMode(.fill)
                .width(160)
                .height(90)
            ```

            A round avatar is a layout's shape around the picture:

            ```swift
            ZStack {
                Image("avatar.png").contentMode(.fill)
            }
            .width(64)
            .height(64)
            .shape(.ellipse)
            .clipsContent(true)
            ```

            ## Downloaded, and moving

            A picture on a server is downloaded, then shown by its bytes. A name that looks like an address is still a file's:

            ```swift
            struct Avatar: View {
                @Environment(\.application) private var application
                @State private var bytes: [UInt8]? = nil
                let address: String

                var body: some View {
                    ZStack {
                        if let bytes {
                            Image(.bytes(bytes)).contentMode(.fill)
                        } else {
                            Image(.person)
                        }
                    }
                    .width(48)
                    .height(48)
                    .onCreated {
                        let response = try await application.send(HTTPRequest(address))
                        if response.status == 200 { bytes = response.body }
                    }
                }
            }
            ```

            A GIF or an animated WebP among the files runs by itself; `.isAnimating($playing)` stops and starts it.

            ## Say what it shows

            A picture that says something needs words for a screen reader; one that only decorates is hidden from it:

            ```swift
            VStack {
                Image("chart.png").accessibilityLabel("Sales, up a third since May")
                Image("divider.png").accessibilityPresence(.hidden)
            }
            ```

            Words with a picture are a [Label](Label.md), a picture that is pressed a [Button](Button.md) of `.shows(.iconOnly)`, and a figure
            drawn by the application a [Path](Path.md) or a [Canvas](Canvas.md).

            ## Where platforms differ

            - GTK shows the first frame of a moving picture alone.
            """#),

        (WebViewContract.self, #"""
            ## A page, or a document of your own

            ```swift
            VStack {
                WebView("https://example.com")
                    .height(300)
                WebView(html: "<h1>Offline</h1><p>Written in place.</p>")
                    .height(120)
            }
            ```

            A document's relative links resolve against the address beside it, `WebView(html: page, baseAddress:
            "https://example.com/")`; without one, Android shows a document of at most 2 MB. The page scrolls itself, so give it a room of its own - a
            grid's `.fill` row - and never a place inside a `ScrollView`.

            ## Back, forward, reload

            What the view is told is a call through its handle; whether there is a page behind arrives in a state:

            ```swift
            struct Browser: View {
                @State private var browser = Control<WebView>()
                @State private var back = false
                @State private var forward = false

                var body: some View {
                    Grid {
                        HStack {
                            Button("Back", policy: .ignoreWhileRunning) { try await browser.goBack() }
                                .isEnabled(back)
                            Button("Forward", policy: .ignoreWhileRunning) { try await browser.goForward() }
                                .isEnabled(forward)
                            Button("Reload", policy: .ignoreWhileRunning) { try await browser.reload() }
                        }
                        .spacing(8)
                        WebView("https://example.com")
                            .canGoBack(into: $back)
                            .canGoForward(into: $forward)
                            .control(browser)
                            .gridRow(1)
                    }
                    .rows(.automatic, .fill)
                }
            }
            ```

            ## Following it, and asking it

            `.onNavigating` is given a `WebNavigation`: the `address` it goes to and its `kind`, `.newPage`, `.back`, `.forward`,
            `.reload`, or `.unknown` where the engine does not say. `.onNavigated` is given a `WebNavigationEnd`, the same two and
            the `result`:

            | Result | The page |
            | --- | --- |
            | `.success` | is on screen |
            | `.cancelled` | was called off, by another address or by the user |
            | `.timeout` | did not come in time |
            | `.failure` | could not be fetched: no network, no such server |
            | `.unknown` | the engine did not say |

            `.onProcessTerminated` says that the page's process died, which `reload()` brings back. A script answers as text - words as they are, a number as it is written, anything else
            as JSON, and an empty string for no value:

            ```swift
            struct Reader: View {
                @State private var page = Control<WebView>()
                @State private var loading = false
                @State private var title = ""

                var body: some View {
                    Grid {
                        HStack {
                            Text(title)
                            Spinner($loading)
                            Button("Title", policy: .ignoreWhileRunning) {
                                title = try await page.evaluateJavaScript("document.title")
                            }
                        }
                        WebView("https://example.com")
                            .onNavigating { _ in loading = true }
                            .onNavigated { _ in loading = false }
                            .control(page)
                            .gridRow(1)
                    }
                    .rows(.automatic, .fill)
                }
            }
            ```

            To open an address in the user's own browser write a [Link](Link.md), or `application.launch`. `.userAgent(_:)` is the
            name the view gives a server that answers by client.

            ## What the head needs

            The engine is the platform's own where it ships one. Windows and Linux do not, so there it is a package apart: an
            application that shows no web page carries no engine, and one that does adds it.

            | Platform | Add |
            | --- | --- |
            | Mac, iPhone, iPad, Web | nothing |
            | Android | the permission `INTERNET` in the manifest ([Android](../hosts/android.md)) |
            | Windows | the package `StateUIWebViewWinUI`, and `WinUIWebViewBackend.register()` before the host runs ([WinUI](../hosts/winui.md#a-web-view)) |
            | GNOME | the package `StateUIWebViewGTK`, and `GTKWebViewBackend.register()` before the host runs ([GTK](../hosts/gtk.md#a-web-view)) |

            Without the package the view's name is in red in its place, and the log says the host realizes no `WebView`. Without
            the permission the view stays empty.

            ## Where platforms differ

            - On the Web it is a frame: the browser tells nothing of a page from another site, and takes no `.userAgent`.
            - Windows gives the user's hand to the page alone: no tap or swipe is heard on the view.
            """#),

        (MapContract.self, #"""
            ## A place

            A map opens on a center and a radius in meters, the circle shown whole whatever the map's proportions:

            ```swift
            Map(region: MapRegion(center: MapLocation(latitude: 50.0617, longitude: 19.9373), radiusMeters: 1500))
                .height(240)
            ```

            `.imagery(.satellite)` or `.hybrid` shows it from above, `.showsTraffic(true)` the traffic. The user pans and zooms
            unless `.isScrollEnabled(false)` and `.isZoomEnabled(false)` say not.

            ## Markers

            ```swift
            struct Place: Identifiable {
                let id: String
                let location: MapLocation
            }

            @State var chosen = ""
            let places = [
                Place(id: "Wawel Castle", location: MapLocation(latitude: 50.0540, longitude: 19.9354)),
                Place(id: "Cloth Hall", location: MapLocation(latitude: 50.0617, longitude: 19.9373)),
            ]

            VStack {
                Map(region: MapRegion(center: MapLocation(latitude: 50.058, longitude: 19.936), radiusMeters: 1200))
                    .markers {
                        places.map { place in
                            MapMarker(place.id, at: place.location)
                                .onSelected { chosen = place.id }
                                .id(place.id)
                        }
                    }
                    .height(240)
                Text(chosen)
            }
            ```

            Give each marker an `.id`, so that one added before it leaves the others where they are.
            `.onLocationClicked { place in … }` hears a tap on the map itself.

            ## Moving it

            The region in the initializer is where the map opens. Afterwards its handle moves it:

            ```swift
            struct Trip: View {
                @State private var map = Control<Map>()

                var body: some View {
                    VStack {
                        Map(region: MapRegion(center: MapLocation(latitude: 52.23, longitude: 21.01), radiusMeters: 5000))
                            .control(map)
                            .height(240)
                        Button("Kraków", policy: .cancelPrevious) {
                            try await map.show(MapRegion(center: MapLocation(latitude: 50.06, longitude: 19.94), radiusMeters: 3000))
                        }
                    }
                }
            }
            ```

            ## Where the user is

            `.showsUserLocation(true)` draws it. The platform asks the user once, in words of yours from the head's `Info.plist`:

            | Platform | Key |
            | --- | --- |
            | iPhone, iPad | `NSLocationWhenInUseUsageDescription` in `Platforms/UIKit/Info.plist` ([UIKit](../hosts/uikit.md)) |
            | Mac | `NSLocationUsageDescription` in `Platforms/AppKit/Info.plist` ([AppKit](../hosts/appkit.md)) |

            Without the words nobody is asked, and the position is never drawn.

            ## Where platforms differ

            - macOS, iOS and iPadOS have a map of their own. Android, Windows, Linux and the Web have none: the application
              registers the one it chooses with the host, with the provider and the key that map needs. Until it does the map's name
              is in red.
            """#),

        (MapMarkerContract.self, #"""
            ## A marker

            A marker marks a place, with a name and a line under it. It is written in a [Map](Map.md)'s `.markers`:

            ```swift
            @State var opened = ""

            Map(region: MapRegion(center: MapLocation(latitude: 52.2479, longitude: 21.0155), radiusMeters: 900))
                .markers {
                    MapMarker("Royal Castle", at: MapLocation(latitude: 52.2479, longitude: 21.0155))
                        .subtitle("Plac Zamkowy 4")
                        .role(.place)
                        .onSelected { opened = "castle" }
                        .onDetailsClicked { opened = "castle's details" }
                }
                .height(240)
            ```

            `.onSelected` hears a tap on the marker, `.onDetailsClicked` one on the callout it opens. `.role(_:)` says what it
            marks - `.place`, `.saved`, `.searchResult` or `.generic` - and the platform draws it so.

            Markers made from data each take an `.id`: without one a marker is known by its place in the list, and one put before
            the others moves them all.
            """#),
    ]

    /// Every icon of the platform, by name, as the page of `Image` lists them.
    private static let iconNames = PlatformIcon.allCases.map { "`.\($0)`" }.sorted().joined(separator: ", ")
}
