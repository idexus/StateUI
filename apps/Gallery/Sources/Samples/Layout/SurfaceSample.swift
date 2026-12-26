import StateUI

/// A surface: the room it is offered, made of a material in its shape - or clear, for the hand; beside it, a spacer.
struct SurfaceSample: SampleContent, ExampleContent {
    // listing: SurfaceSample
    /// Whether the room between the words is a spacer rather than a surface.
    @State private var spaced = false

    /// How many taps the clear surface heard.
    @State private var taps = 0
    // listing: end

    static let id = "surface"
    static let title = "Surface and spacer"
    static let summary = "Room made of a color, a gradient, a blur or glass: the room offered, or the room left."

    // listing: SurfaceSample
    var body: some View {
        VStack {
            SectionTitle("Offered or left")

            // Along a stack a surface is as long as it says: the one between the words says nothing, so it gets no
            // room and is gone; the one at the foot says 24 and stands 24 tall. A spacer pushes, taking the rest.
            VStack {
                Text("Top")
                if spaced {
                    Spacer()
                        .background(Palette.accent)
                        .shape(.roundedRectangle(10))
                } else {
                    Surface(Palette.accent)
                        .shape(.roundedRectangle(10))
                }
                Text("Bottom")
                Surface(Palette.brand)
                    .height(24)
                    .shape(.roundedRectangle(6))
            }
            .spacing(8)
            .height(160)

            Toggle("A spacer, not a surface", isOn: $spaced).kind(.switch)
                .accessibilityIdentifier("surface.spaced")

            SectionTitle("Across")

            // As wide as it says, as tall as its row offers.
            HStack {
                Surface(Palette.accent)
                    .width(4)
                Text("Take the room you are given.")
                    .font(.attributes(.italic))
                    .padding(horizontal: 0, vertical: 8)
            }
            .spacing(10)

            SectionTitle("Made of")

            // Each over a stripe of color, so what it lets through shows.
            Grid {
                tile("Color", Surface(Palette.accent), over: .tomato, words: Palette.onAccent).gridColumn(0)
                tile("Gradient", Surface(Palette.identity), over: .gold, words: Palette.onAccent).gridColumn(1)
                tile("Blur", Surface(.blur(.regular)), over: .steelBlue).gridColumn(2)
                tile("Glass", Surface(.glass(.regular)), over: .white).gridColumn(3)
            }
            .columns(.fill, .fill, .fill, .fill)
            .height(110)
            .shape(.roundedRectangle(14))
            .clipsContent(true)

            SectionTitle("For the hand")

            // Clear, only outlined, it still hears a tap anywhere on it.
            ZStack {
                Text(taps == 0 ? "Tap anywhere here" : taps == 1 ? "Tapped once" : "Tapped \(taps) times")
                    .alignment(horizontal: .center, vertical: .center)
                Surface()
                    .shape(.roundedRectangle(14))
                    .stroke(Palette.outline)
                    .lineWidth(1)
                    .onTapped { taps += 1 }
                    .accessibilityIdentifier("surface.hand")
            }
            .height(80)
        }
        .spacing(12)
    }

    /// A rounded surface with its name in its middle, standing alike on every side in a stripe of `stripe`.
    private func tile(_ name: String, _ surface: Surface, over stripe: Color, words: Color = Palette.text) -> ZStack {
        ZStack {
            Surface(stripe)
            surface
                .shape(.roundedRectangle(10))
                .margin(12)
            Text(name)
                .font(.size(12).weight(.bold))
                .textColor(words)
                .alignment(horizontal: .center, vertical: .center)
        }
    }
    // listing: end

    var notes: (any View)? {
        Text("A `Surface` is made of what it is given - a color, a gradient, a blur or glass - in its box's "
            + "shape, outlined where it says so, and takes the room it is offered. A `Spacer` pushes: in a "
            + "stack it takes the room the others leave, and it may be drawn alike.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
