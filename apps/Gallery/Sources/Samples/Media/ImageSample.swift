import StateUI

/// Pictures from the app's resources: fitted, filled, and one per theme.
struct ImageSample: SampleContent, ExampleContent {
    static let id = "image"
    static let title = "Image"
    static let summary = "A picture from the app's resources, asked for by name."

    // listing: ImageSample
    /// Whether the picture with frames runs them.
    @State private var animates = true
    @Environment(\.device) private var device

    var body: some View {
        VStack {
            HStack {
                Image("nav_home.png")
                    .width(48)
                    .height(48)

                Image("nav_layout.png")
                    .width(48)
                    .height(48)

                Image("nav_input.png")
                    .width(48)
                    .height(48)

                Image("nav_shell.png")
                    .width(48)
                    .height(48)
            }
            .spacing(16)
            .alignment(horizontal: .center)

            SectionTitle("Fit, fill or stretch")

            // The same square picture in the same wide box, so the only
            // difference between the three is the content mode.
            HStack {
                VStack {
                    Image("nav_media.png")
                        .contentMode(.fit)
                        .width(96)
                        .height(60)
                        .background(Palette.well)

                    Text(".contentMode(.fit)")
                        .font(.size(11))
                        .textColor(Palette.subtle)
                        .textAlignment(horizontal: .center)
                }
                .spacing(4)

                VStack {
                    Image("nav_media.png")
                        .contentMode(.fill)
                        .width(96)
                        .height(60)
                        .background(Palette.well)

                    Text(".contentMode(.fill)")
                        .font(.size(11))
                        .textColor(Palette.subtle)
                        .textAlignment(horizontal: .center)
                }
                .spacing(4)

                VStack {
                    Image("nav_media.png")
                        .contentMode(.stretch)
                        .width(96)
                        .height(60)
                        .background(Palette.well)

                    Text(".contentMode(.stretch)")
                        .font(.size(11))
                        .textColor(Palette.subtle)
                        .textAlignment(horizontal: .center)
                }
                .spacing(4)
            }
            .wraps(true)
            .spacing(16)
            .alignment(horizontal: .center)

            SectionTitle("One per theme")

            // An Image has no tint, so what changes with the theme is the FILE:
            // `nav_gestures_dark.png` stands beside `nav_gestures.png` in the
            // application's pictures, and is drawn in its place while the theme
            // is dark. `warning.png` has no such file and is drawn as it is.
            HStack {
                Image("nav_gestures.png")
                    .width(32)
                    .height(32)

                Text("a dark file beside it - switch the system between light and dark")
                    .font(.size(13))
                    .alignment(vertical: .center)
            }
            .spacing(12)

            HStack {
                Image("warning.png")
                    .width(32)
                    .height(32)

                Text("one file, the same in both themes")
                    .font(.size(13))
                    .alignment(vertical: .center)
            }
            .spacing(12)

            SectionTitle("A picture with frames")

            // A GIF runs its frames while `isAnimating` says so, and stands on
            // the one it reached while it does not.
            HStack {
                Image("dots_turning.gif")
                    .isAnimating($animates)
                    .width(48)
                    .height(48)
                    .accessibilityIdentifier("image.turning")

                // The switch stands where the platform starts and stops a
                // picture's frames: elsewhere it would promise what is not.
                if device.honors(ImageContract.isAnimating) {
                    Toggle("Animating", isOn: $animates).kind(.switch)
                        .accessibilityIdentifier("image.animates")
                        .alignment(vertical: .center)
                }
            }
            .spacing(12)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("The first row is the sidebar's own icons: SVGs in `Resources/Images`, "
                + "each asked for by its `.png` name. Where the build makes no PNG of that "
                + "name, a host that draws vector pictures loads the SVG of the same name; "
                + "UIKit and Android load the PNG the build draws from it.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("`.contentMode` is the choice between showing all of the picture and filling "
                + "every corner: `.fit` keeps the whole picture and leaves room on "
                + "two sides, `.fill` covers the box and crops what will not fit, `.stretch` "
                + "covers it whole and gives up the picture's proportions.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("An `Image` has no tint, so a picture that has to read on both themes is "
                + "two files: `name_dark.png` beside `name.png` is drawn in its place while "
                + "the theme is dark, picked as the view is built - so a change of theme "
                + "builds the views showing one again. No code names the dark file.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("A picture that HAS frames - a GIF, an animated WebP - runs them, and "
                + "`.isAnimating(false)` stands it on the frame it reached; a still one has "
                + "none to run. It is a property "
                + "rather than an act, so a paused animation is a state the tree describes "
                + "and a rebuild cannot lose. A host that cannot start and stop a picture's "
                + "frames shows the GIF as its platform shows one, and the platform contract "
                + "marks where; there `device.honors(ImageContract.isAnimating)` is false and "
                + "the switch is left out.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}
