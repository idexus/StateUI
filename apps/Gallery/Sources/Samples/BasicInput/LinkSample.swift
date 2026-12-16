import StateUI

/// Words opening an address in the application the system gives it: a page, a mail, and a page a state holds and names.
struct LinkSample: SampleContent, ExampleContent {
    // listing: LinkSample
    @State private var page = "https://www.swift.org"
    @State private var opened = 0
    @State private var enabled = true

    static let pages = ["https://www.swift.org", "https://developer.apple.com", "https://developer.android.com"]
    // listing: end

    static let id = "link"
    static let title = "Link"
    static let summary = "Words that open a page in the browser, or a new mail."

    static var code: String { Listings.joined("AppStyles.linkKeys", "AppStyles.links", "LinkSample") }

    // listing: LinkSample
    var body: some View {
        VStack {
            Link("Swift's home page", address: "https://www.swift.org")
                .isEnabled(enabled)
                .onClicked { opened += 1 }

            Link("Write to us", address: "mailto:hello@example.com")
                .isEnabled(enabled)
                .onClicked { opened += 1 }

            // Its words and its address are carried from the state: choosing
            // another page changes what the link says and where it leads,
            // with no render of this view.
            Link($page, address: $page)
                .isEnabled(enabled)
                .onClicked { opened += 1 }

            Picker(Self.pages, selection: $page) { $0 }
                .placeholder("Page")

            // A link in a box, a picture beside its words: its look is a keyed style, and it opens its address still.
            Link("Swift on GitHub", address: "https://github.com/swiftlang/swift")
                .icon(.link)
                .style(.boxed)
                .isEnabled(enabled)
                .onClicked { opened += 1 }

            // An action as its words alone: a keyed style takes its box away, and it stays a button.
            Button("Start the count again") { opened = 0 }
                .style(.wordsAlone)
                .alignment(horizontal: .start)
                .isEnabled(enabled)

            Text("Opened \(opened) time\(opened == 1 ? "" : "s")")
                .font(.size(14))

            SwitchRow("Enabled", $enabled)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? { nil }
}
