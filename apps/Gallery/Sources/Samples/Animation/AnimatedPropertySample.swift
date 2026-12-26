import StateUI

/// A color, a size, a padding and a font size of two views, each a field of
/// one state, moved through that field's channel.
struct AnimatedPropertySample: SampleContent, ExampleContent {
    // listing: AnimatedPropertySample
    /// How the panel and its caption look: five values a button may move,
    /// each on its own.
    struct Panel {
        var background = AppColors.lineDark
        var height = 90.0
        var padding = Insets(16)
        var textColor = AppColors.ink
        var fontSize = 17.0
    }

    @State private var panel = Panel()   // handed on field by field: no reader
    // listing: end

    static let id = "animatedProperty"
    static let title = "Animated properties"
    static let summary = "A color, a size and a padding of a view, each a state's field moved through its channel."

    // listing: AnimatedPropertySample
    var body: some View {
        VStack {
            // Each view is handed a FIELD of the state, `$panel.height`, and a
            // binding makes no reader: this stands at one build while five
            // of them travel. A button moves a field through its channel.
            DebugInfoLabel()

            ZStack {
                Grid {
                    Text("A property, carried")
                        .font(size: $panel.fontSize)
                        .textColor($panel.textColor)
                        .alignment(horizontal: .center, vertical: .center)
                }
                .background(AppColors.violetLight)
            }
            .style(.card)
            .background($panel.background)
            .padding($panel.padding)
            .height($panel.height)
            .stroke(.transparent)
            .shape(.roundedRectangle(12))

            HStack {
                button("Color") {
                    guard let background = $panel.background.motionChannel else { return }
                    let color = try background.move(to: AppColors.swiftOrangeDeep, .eased(.milliseconds(500)))
                    guard case .reached = try await color.result() else { return }

                    // The caption sits on the violet field inside the panel
                    // rather than on the panel itself, so what it goes to is
                    // white, the color that reads on that field.
                    try $panel.textColor.motionChannel?.move(to: AppColors.white, .eased(.milliseconds(500)))
                }

                button("Size") {
                    try $panel.height.motionChannel?.move(to: 160, .eased(.milliseconds(900), curve: .cubicInOut))
                }

                button("Padding") {
                    guard let padding = $panel.padding.motionChannel else { return }
                    let out = try padding.move(to: Insets(48), .eased(.milliseconds(400)))
                    guard case .reached = try await out.result() else { return }

                    try padding.move(to: Insets(16), .eased(.milliseconds(400)))
                }
            }
            .spacing(8)
            .wraps(true)
            .alignment(horizontal: .center)

            HStack {
                button("Text size") {
                    guard let size = $panel.fontSize.motionChannel else { return }
                    let grown = try size.move(to: 28, .eased(.milliseconds(400)))
                    guard case .reached = try await grown.result() else { return }

                    try size.move(to: 17, .eased(.milliseconds(400), curve: .cubicIn))
                }

                // Where the panel stands as this is pressed is where it
                // stays, and the height the state holds from then on.
                Button("Stop") { try $panel.height.motionChannel?.stop() }

                button("Back") {
                    // EVERYTHING THE OTHER BUTTONS LEAVE CHANGED - the height
                    // and the two colors. The padding and the text size send
                    // themselves back, so there is nothing here for them.
                    try $panel.height.motionChannel?.move(to: 90, .eased(.milliseconds(400), curve: .cubicInOut))
                    try $panel.background.motionChannel?.move(to: AppColors.lineDark, .eased(.milliseconds(400)))
                    try $panel.textColor.motionChannel?.move(to: AppColors.ink, .eased(.milliseconds(400)))
                }
            }
            .spacing(8)
            .wraps(true)
            .alignment(horizontal: .center)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Each button moves one field of the state behind the panel and its caption, "
                + "through that field's channel. The build counter stays still while they move.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Size takes the panel's height to 160 slowly enough to press Stop "
                + "half way. Back restores what the other buttons leave changed.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }

    // listing: AnimatedPropertySample
    /// One of the buttons that move something, all of which look the same.
    private func button(_ caption: String, _ act: @escaping EventHandler) -> Button {
        Button(caption, policy: .cancelPrevious, action: act)
    }
    // listing: end
}
