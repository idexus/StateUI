import StateUI

/// A spinner started and stopped by one flag.
struct SpinnerSample: SampleContent, ExampleContent {
    // listing: SpinnerSample
    @State private var loading = true
    // listing: end

    static let id = "spinner"
    static let title = "Spinner"
    static let summary = "Turning while work with no measurable length runs."

    // listing: SpinnerSample
    var body: some View {
        VStack {
            // The flag is handed over, `$loading`, so starting and stopping
            // builds nothing: the host turns the spinner on and off.
            DebugInfoLabel()

            Spinner($loading)
                .tint(Palette.accent)
                .height(48)

            Toggle("Working", isOn: $loading).kind(.switch)
                .accessibilityIdentifier("spinner.loading")
                .tint(Palette.accent)
                .alignment(horizontal: .center)

        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("A still spinner is also an INVISIBLE one on most platforms, which is why "
                + "`Spinner($loading)` is usually the whole of it - there is "
                + "nothing to hide by hand.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("A spinner says \"wait\"; a `ProgressBar` says \"how much longer\". Use the "
                + "bar wherever the work can be counted.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("No two-way binding, unlike the inputs: nothing about a spinner is the "
                + "user's to change, so `Spinner($loading)` carries the state one way.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }
}
