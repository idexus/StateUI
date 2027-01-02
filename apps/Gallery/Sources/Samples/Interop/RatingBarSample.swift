import StateUI

/// One binding connects a custom rating control, a slider and a read-only label.
struct RatingBarSample: SampleContent, ExampleContent {
    static let id = "ratingBar"
    static let title = "Star rating"
    static let summary = "Tap a star or drag the slider, then try the two buttons."

    // listing: RatingBarSample
    @State private var stars = 1.0

    var body: some View {
        VStack {
            RatingBar($stars)
                .alignment(horizontal: .center)
                .accessibilityIdentifier("rating.stars")
            Slider($stars)
                .maximum(5)
                .accessibilityLabel("Rating")
                .accessibilityIdentifier("rating.slider")
            Text($stars.convert { "\(Int($0)) out of 5" })
                .textAlignment(horizontal: .center)
                .accessibilityIdentifier("rating.label")
            Grid {
                Button("One star") { stars = 1 }
                    .accessibilityIdentifier("rating.one")
                Button("Five stars") { stars = 5 }
                    .accessibilityIdentifier("rating.five")
                    .gridColumn(1)
            }
            .columns(.fill, .fill)
            .columnSpacing(8)
        }
        .spacing(12)
        .motionLaw(.eased(.milliseconds(800)), for: $stars)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("The Gallery registers its own `RatingBar` with each host. Both controls edit the same rating. "
                + "Passing `$stars` lets the controls and the label update without rebuilding the stack.")
                .font(.size(12))
                .textColor(Palette.subtle)
            Text("Press Five stars, then One star before the slider arrives. The label uses `convert` to show "
                + "the new target immediately. The stars and the slider change direction together.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }

    static let codeHeading = "In StateUI"
    static var code: String { Listings.joined("RatingBarSample", "RatingBar") }

    #if APPKIT
    static let hostCode = HostCode(in: InteropHost.name, marked: "RatingBarSample.AppKit.swift")
    #elseif UIKIT
    static let hostCode = HostCode(in: InteropHost.name, marked: "RatingBarSample.UIKit.swift")
    #elseif ANDROID
    static let hostCode = HostCode(in: InteropHost.name, marked: "RatingBarSample.Android.swift", "RatingBarSample.Android.java")
    #elseif GTK
    static let hostCode = HostCode(in: InteropHost.name, marked: "RatingBarSample.GTK.swift")
    #elseif WINUI
    static let hostCode = HostCode(in: InteropHost.name, marked: "RatingBarSample.WinUI.swift", "RatingBarSample.WinUI.cpp")
    #elseif WEB
    static let hostCode = HostCode(in: InteropHost.name, marked: "RatingBarSample.Web.swift", "RatingBarSample.Web.javascript")
    #endif
}
