import StateUI

/// Rows and columns with each child's place written on the child.
struct GridSample: SampleContent {
    static let id = "grid"
    static let title = "Grid"
    static let summary = "Rows and columns, with each child's place written on the child."

    var examples: [Example] {
        [Example(GridPlacement()), Example(ButtonRow()), Example(ColumnsFromData()), Example(ResponsiveForm())]
    }
}

/// Four cells - one down two rows, one across both columns - and a column
/// whose width a switch changes.
private struct GridPlacement: ExampleContent {
    // listing: GridPlacement
    @State private var wideSecondColumn = true

    var body: some View {
        VStack {
            // `wideSecondColumn` is read here, so flipping its switch builds
            // this closure - and the cells cross to their new places.
            DebugInfoLabel()

            Grid {
                // One cell down the whole left side, beside two that stay in
                // a row each.
                GridCell(text: "Column 0, Rows 0 and 1", color: Color(hex: 0xE53935))
                    .gridRowSpan(2)

                GridCell(text: "Column 1, Row 0", color: Color(hex: 0x1E88E5))
                    .gridColumn(1)

                GridCell(text: "Column 1, Row 1", color: Color(hex: 0x8E24AA))
                    .gridRow(1)
                    .gridColumn(1)

                GridCell(text: "Row 2, spanning both columns", color: Color(hex: 0xF4511E))
                    .gridRow(2)
                    .gridColumnSpan(2)
            }
            .rows(.fixed(64, count: 2), .automatic)
            .columns(.fill, .proportional(wideSecondColumn ? 2 : 1))
            .rowSpacing(10)
            .columnSpacing(10)

            // Changing a definition patches the grid in place: the cells keep
            // their controls and only the column widths move.
            SwitchRow("Second column twice as wide", $wideSecondColumn)
                .alignment(horizontal: .center)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Where a view sits is written on the view - `.gridRow(1)`, "
                + "`.gridColumn(1)` - and those modifiers are on every view, because any "
                + "view can be a grid child.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("A span counts from the view's own cell: `.gridRowSpan(2)` on the red "
                + "cell covers rows 0 and 1 and the spacing between them, and "
                + "`.gridColumnSpan(2)` does the same across. A cell nothing is placed in "
                + "stays empty.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("A row or column is `.fixed(64)`, `.automatic`, `.fill` or `.proportional(2)`; "
                + "`count` repeats it - `.fixed(64, count: 2)` is two rows 64 points tall.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}

// listing: GridPlacement
/// One colored cell, composed rather than built inline - and placed with
/// `.gridRow`, `.gridColumn` and the spans like any other view.
private struct GridCell: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.size(12))
            .textColor(.white)
            .background(color)
            .padding(8)
            .textAlignment(horizontal: .center, vertical: .center)
    }
}
// listing: end

/// Two buttons sharing a row alike, and the first across both columns when
/// the second is hidden.
private struct ButtonRow: ExampleContent {
    // listing: ButtonRow
    @State private var second = true

    var body: some View {
        VStack {
            // Two columns of one share each. Alone, the first button spans
            // both and asks its width of them, so its row stays a button tall.
            Grid {
                Button("Details") {}
                    .gridColumnSpan(second ? 1 : 2)

                if second {
                    Button("Undo") {}
                        .gridColumn(1)
                }
            }
            .columns(.fill, .fill)
            .columnSpacing(10)

            SwitchRow("Second button", $second)
                .alignment(horizontal: .center)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("Turn the second button off: the first spans both columns at a button's height.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

/// A column for each field a record shows, each as wide as its field says -
/// a list the program works out, handed to `.columns` whole.
private struct ColumnsFromData: ExampleContent {
    // listing: ColumnsFromData
    @State private var showsEmail = false

    /// The fields the table shows, in order: the list the columns are read from.
    var fields: [(title: String, value: String, width: Double)] {
        [("Name", "Ada", 80), ("City", "Kraków", 70)] + (showsEmail ? [("Email", "ada@example.com", 120)] : [])
    }

    var body: some View {
        VStack {
            Grid {
                // The titles in the first row, the values under them.
                ForEach(Array(fields.enumerated()), id: \.element.title) { column, field in
                    Text(field.title)
                        .font(.size(12).weight(.bold))
                        .gridColumn(column)
                }
                ForEach(Array(fields.enumerated()), id: \.element.value) { column, field in
                    Text(field.value)
                        .font(.size(12))
                        .gridRow(1)
                        .gridColumn(column)
                }
            }
            .columns(fields.map { .fixed($0.width) })
            .rowSpacing(6)
            .columnSpacing(10)
            .alignment(horizontal: .center)

            SwitchRow("Email column", $showsEmail)
                .alignment(horizontal: .center)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("Turn the email column on: the list of fields grows by one, and so do the columns.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

private struct ResponsiveForm: ExampleContent {
    // listing: ResponsiveForm
    @State private var previewHeight = 48.0
    @State private var homeWidth = 240.0
    @State private var workWidth = 180.0

    var body: some View {
        VStack {
            HStack {
                Adaptive(byHeight: Thresholds("One line").from(44, "Up to two lines")) { label in
                    Text(label).font(.size(14)).alignment(vertical: .center)
                        .accessibilityIdentifier("preview.lines")
                }
                .width(110).height($previewHeight)
                Slider($previewHeight).minimum(28).maximum(60)
                    .accessibilityLabel("Preview height")
                    .accessibilityIdentifier("preview.height")
                    .width(140)
            }
            Contact(title: "Home", width: $homeWidth, height: $previewHeight)
            Separator()
            Contact(title: "Work", width: $workWidth, height: $previewHeight)
        }
        .spacing(16)
    }

    private struct Contact: View {
        let title: String
        let width: Binding<Double>
        let height: Binding<Double>
        @State private var name = ""
        @State private var city = ""

        var body: some View {
            let sideBySide = Thresholds(false).from(220, true)
            VStack {
                Grid {
                    Text(title).font(.size(16).weight(.semibold))
                        .alignment(vertical: .center)
                    Slider(width).minimum(160).maximum(260)
                        .accessibilityLabel(title + " width")
                        .accessibilityIdentifier(title + ".width")
                        .gridColumn(1)
                }
                .columns(.automatic, .fill)
                .rows(.automatic)
                .columnSpacing(12)
                .maximumWidth(300)

                // The slider gives this grid its width. Each map converts the same Boolean choice.
                Adaptive(byWidth: sideBySide) { across in
                    Text(across ? "Two columns" : "One column")
                }
                .height(24)
                .width(width)
                Grid {
                    TextField($name).placeholder("Name")
                    TextField($city).placeholder("City")
                        .accessibilityIdentifier(title + ".city")
                        .gridRow(byWidth: sideBySide.map { across in across ? 0 : 1 })
                        .gridColumn(byWidth: sideBySide.map { across in across ? 1 : 0 })
                }
                .columns(byWidth: sideBySide.map { across in [.fill(count: across ? 2 : 1)] })
                .rows(byWidth: sideBySide.map { across in [.automatic(count: across ? 1 : 2)] })
                .columnSpacing(8).rowSpacing(8)
                .width(width)

                Adaptive { size in
                    size.width >= 220 && size.height >= 44
                } content: { expanded in
                    VStack {
                        Text(name.isEmpty ? "Name" : name).maximumLines(1)
                        if expanded {
                            Text(city.isEmpty ? "City" : city).font(.size(13))
                                .maximumLines(1).textColor(Palette.subtle)
                                .accessibilityIdentifier(title + ".preview.city")
                        }
                    }
                    .spacing(2)
                    .alignment(vertical: .center)
                }
                .width(width).height(height).background(Palette.well)
            }
            .spacing(8)
        }
    }
    // listing: end

    var notes: (any View)? {
        Text("Change the preview height and each form’s width. The city appears when both dimensions allow it.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
