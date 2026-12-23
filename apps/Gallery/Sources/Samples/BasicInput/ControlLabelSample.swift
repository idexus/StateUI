import StateUI

/// One label describing a control wherever it stands: the same button, toggle and link on the page, on its bar, behind the
/// bar's overflow and in a menu, their words and pictures changed as the reader asks.
struct ControlLabelSample: SampleContent, ExampleContent {
    static let id = "control-label"
    static let title = "A control's label"
    static let summary = "One button, toggle and link, written once and shown on the page, on its bar and in a menu."

    // listing: ControlLabelSample
    @State private var title = "Save"
    @State private var picture = Picture.star
    @State private var side = IconSide.automatic
    @State private var enabled = true
    @State private var locked = false
    @State private var lockWaits = false
    @State private var saves = 0

    /// The pictures the button's label may take, one of them none.
    enum Picture: CaseIterable {
        case star, save, none

        var icon: ImageSource? {
            switch self {
            case .star: .star
            case .save: .save
            case .none: nil
            }
        }
    }

    /// The button as every place takes it: the page stands its picture
    /// where the label says, a bar and a menu where they do.
    private var save: Button {
        Button {
            saves += 1
        } label: {
            Label($title, icon: picture.icon).iconSide($side)
        }
        .isEnabled(enabled)
    }

    /// One picture while on, another while off.
    private var lock: Toggle {
        Toggle(isOn: $locked) { Label("Lock", icon: .lock) }
            .offIcon(.unlock)
    }

    private var docs: Link {
        Link(address: "https://github.com/swiftlang/swift") {
            Label("Swift on GitHub", icon: .link)
        }
    }

    var body: some View {
        VStack {
            HStack {
                save.accessibilityIdentifier("control-label.save")
                lock.kind(.button).accessibilityIdentifier("control-label.lock")
            }
            .spacing(12)

            docs

            Text("Saved \(saves) times, \(locked ? "locked" : "unlocked")")
                .font(.size(14))
                .accessibilityIdentifier("control-label.said")

            Text("Open this line's menu")
                .padding(horizontal: 14, vertical: 10)
                .background(Palette.raised)
                .contextMenu {
                    save
                    lock
                    docs
                }

            TextField($title)
                .placeholder("Words")
                .accessibilityIdentifier("control-label.words")

            Picker(Picture.allCases, selection: $picture) { Label("\($0)".titled, icon: $0.icon) }
                .accessibilityLabel("Picture")
                .accessibilityIdentifier("control-label.picture")

            Picker(IconSide.allCases, selection: $side) { "\($0)".titled }
                .accessibilityLabel("Picture's side")

            SwitchRow("Enabled", $enabled)
            SwitchRow("Lock behind More", $lockWaits)
        }
        .spacing(16)
        .toolbar {
            save
            lock.placement(at: lockWaits ? .overflow : nil)
            docs.placement(at: .overflow)
        }
    }
    // listing: end

    var notes: (any View)? {
        Text("Change the words, the picture and its side, then look at the page, the bar and the menu. The page stands the "
            + "picture on the side the label says; a bar and a menu stand it their own way. The link waits behind the bar's "
            + "More.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
