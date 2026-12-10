import StateUI

/// A layout's own box: its background and its outline on the shape it names, and what it holds cut to that shape.
struct OutlineSample: SampleContent, ExampleContent {
    // listing: OutlineSample
    @State private var clips = true
    // listing: end

    static let id = "outline"
    static let title = "Shape and outline"
    static let summary = "A stack, a grid or a ZStack paints its own background and outline, in the shape you give it."

    // listing: OutlineSample
    var body: some View {
        VStack {
            VStack {
                Text("A column")
                    .font(.size(15))
                Text("rounded, with a hairline")
                    .font(.size(13))
                    .textColor(Palette.subtle)
            }
            .spacing(2)
            .padding(16)
            .stroke(Palette.outline)
            .lineWidth(1)
            .shape(.roundedRectangle(12))

            HStack {
                Text("A row,")
                    .font(.size(15))
                Text("square and thicker")
                    .font(.size(15))
            }
            .spacing(6)
            .padding(16)
            .stroke(Palette.accent)
            .lineWidth(3)
            .shape(.rectangle)

            // Its ends round whole however wide it stands.
            HStack {
                Text("A capsule, as wide as its row")
                    .font(.size(15))
            }
            .padding(horizontal: 20, vertical: 10)
            .stroke(Palette.accent)
            .lineWidth(2)
            .shape(.capsule)

            ZStack {
                Text("An ellipse")
                    .font(.size(15))
                    .horizontalAlignment(.center)
                    .verticalAlignment(.center)
            }
            .padding(24)
            .stroke(Palette.accent)
            .shape(.ellipse)

            // The box fills the ZStack; its corners are cut only while the
            // ZStack clips what it holds.
            ZStack {
                Rectangle()
                    .fill(Palette.accent)
            }
            .shape(.roundedRectangle(24))
            .clipsContent(clips)
            .height(60)

            SwitchRow("Cut what it holds", $clips)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("The shape is `.rectangle`, `.roundedRectangle(radius)`, `.capsule` or `.ellipse`: the layout's background is "
            + "painted to it and its outline follows it. `.clipsContent(true)` cuts what the layout holds to it too.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
