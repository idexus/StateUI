import StateUI

/// One value selected out of a list - offered as a menu, as segments or as radio buttons - opened by the user or by a
/// button.
struct PickerSample: SampleContent, ExampleContent {
    // listing: PickerSample
    /// The values on offer.
    enum SizeChoice: CaseIterable, Equatable {
        case small, medium, large
    }

    /// The value selected, nil while none is.
    @State private var size: SizeChoice? = .medium
    @State private var limited = false
    @State private var closed = 0
    @State private var opened = 0
    @State private var showing = false

    /// The device, by its name: whether its platform opens a list at the program's asking.
    @Environment(\.device) private var device
    // listing: end

    static let id = "picker"
    static let title = "Picker"
    static let summary = "One value selected out of a list, as a menu, as segments or as radio buttons."

    // listing: PickerSample
    private func applyLimit() {
        if limited && size == .large { size = .medium }
    }

    var body: some View {
        VStack {
            // The selection and the count are read here, so a pick builds this
            // closure - and a write of OURS raises no event at all.
            DebugInfoLabel()

            Picker(SizeChoice.allCases, selection: $size) { "\($0)".titled }
                .accessibilityIdentifier("picker.size")
                .accessibilityLabel("Size")
                .placeholder("Size")
                // Both ways, so a button elsewhere can open the list and the
                // user's closing writes it back. The event answers the user
                // and the platform - never this side's own write.
                .isOpen($showing)
                .onOpened { opened += 1 }
                .onClosed { closed += 1 }
                .onSelectionChanged(applyLimit)

            // Only where the platform opens a list at the program's asking.
            if device.honors(PopupElementContract.isOpen, on: PickerContract.self) {
                Button("Open the list") { showing = true }
                    .alignment(horizontal: .center)
            }

            // The same selection, offered as segments and as radio buttons.
            Picker(SizeChoice.allCases, selection: $size) { "\($0)".titled }
                .accessibilityIdentifier("picker.segments")
                .accessibilityLabel("Size as segments")
                .kind(.segmented)
                .onSelectionChanged(applyLimit)

            Picker(SizeChoice.allCases, selection: $size) { "\($0)".titled }
                .accessibilityIdentifier("picker.radio")
                .accessibilityLabel("Size as radio buttons")
                .kind(.radio)
                .onSelectionChanged(applyLimit)

            Toggle("Limit to Medium", isOn: $limited)
                .kind(.switch)
                .accessibilityIdentifier("picker.limit")
                .onChanged(limited) { applyLimit() }

            Text(size.map { "Selected: \($0)" } ?? "Nothing selected")
                .font(.size(17))
                .textAlignment(horizontal: .center)

            Text("Opened \(opened)x, closed \(closed)x")
                .font(.size(13))
                .textAlignment(horizontal: .center)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("The selection is one of the values, not a place in the list: "
                + "nil while nothing is selected, and the same value however the list is ordered.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Enable Limit to Medium, then choose Large. All three controls should show Medium.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("`isOpen($showing)` goes both ways: the button opens the list without "
                + "touching it, and when the platform closes it on its own - a tap outside, "
                + "a selection made - the state is written back.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("THE COUNT ONLY MOVES FOR A USER. Opening the list with the button "
                + "leaves `opened` where it was: that open is this side's own write, and "
                + "a write made here never comes back as an event. Tap the field itself "
                + "and the count goes up.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }
}
