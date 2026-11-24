import StateUI

/// A color, a size, a padding and a font size of two views, each moved through
/// the view's own aim.
struct AnimatedPropertySample: SampleContent, ExampleContent {
    // listing: AnimatedPropertySample
    @Aim(ZStack.self) private var panel
    @Aim(Text.self) private var caption
    // listing: end

    static let id = "animatedProperty"
    static let title = "Animated properties"
    static let summary = "A color, a size and a padding of a view moved through its aim."

    // listing: AnimatedPropertySample
    var body: some View {
        VStack {
            // No state stands behind the panel or the caption: a button
            // moves a property of the view itself through its aim, so this
            // stands at one build while five of them travel.
            DebugInfoLabel()

            ZStack {
                Grid {
                    // What a movement starts from is what the view says.
                    Text("A property, carried")
                        .fontSize(17) // listing: keep
                        .textColor(AppColors.ink) // listing: keep
                        .horizontalAlignment(.center)
                        .verticalAlignment(.center)
                        .aim(caption)
                }
                .background(AppColors.violetLight)
            }
            .style(.card)
            .background(AppColors.lineDark) // listing: keep
            .padding(Insets(16)) // listing: keep
            .height(90)
            .stroke(.transparent)
            .shape(.roundedRectangle(12))
            .aim(panel)

            HStack {
                button("Color") {
                    let color = try panel.move(
                        \.background, to: .color(AppColors.swiftOrangeDeep), .eased(.milliseconds(500)))
                    guard case .reached = try await color.result() else { return }

                    // The caption sits on the violet field inside the panel
                    // rather than on the panel itself, so what it goes to is
                    // white, the color that reads on that field.
                    try caption.move(\.textColor, to: AppColors.white, .eased(.milliseconds(500)))
                }

                button("Size") {
                    try panel.move(\.height, to: 160, .eased(.milliseconds(900), curve: .cubicInOut))
                }

                button("Padding") {
                    let out = try panel.move(\.padding, to: Insets(48), .eased(.milliseconds(400)))
                    guard case .reached = try await out.result() else { return }

                    try panel.move(\.padding, to: Insets(16), .eased(.milliseconds(400)))
                }
            }
            .spacing(8)
            .horizontalAlignment(.center)

            HStack {
                button("Text size") {
                    let grown = try caption.move(\.fontSize, to: 28, .eased(.milliseconds(400)))
                    guard case .reached = try await grown.result() else { return }

                    try caption.move(\.fontSize, to: 17, .eased(.milliseconds(400), curve: .cubicIn))
                }

                // Where the panel stands as this is pressed is where it stays.
                Button("Stop")
                    .onClicked { try panel.stop(\.height) }

                button("Back") {
                    // EVERYTHING THE OTHER BUTTONS LEAVE CHANGED - the height
                    // and the two colors. The padding and the text size send
                    // themselves back, so there is nothing here for them.
                    try panel.move(\.height, to: 90, .eased(.milliseconds(400), curve: .cubicInOut))
                    try panel.move(\.background, to: .color(AppColors.lineDark), .eased(.milliseconds(400)))
                    try caption.move(\.textColor, to: AppColors.ink, .eased(.milliseconds(400)))
                }
            }
            .spacing(8)
            .horizontalAlignment(.center)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Each button moves a property of the panel or of the caption through "
                + "the view's aim. The build counter stays still while they move.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("Size takes the panel's height to 160 slowly enough to press Stop "
                + "half way. Back restores what the other buttons leave changed.")
                .fontSize(12)
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }

    // listing: AnimatedPropertySample
    /// One of the buttons that move something, all of which look the same.
    private func button(_ caption: String, _ act: @escaping EventHandler) -> Button {
        Button(caption)
            .onClicked(policy: .cancelPrevious, act)
    }
    // listing: end
}
