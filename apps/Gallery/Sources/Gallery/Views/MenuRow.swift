// One row of the menu.

import StateUI

/// A picture, a caption, and somewhere to go.
///
/// A button showing content of its own - which is the whole of what a sidebar
/// row is: one control to the hand, the keyboard and a screen reader, named by
/// its words, with the picture and the caption laid out as the row wants them.
/// The application knows which row is the current one because it holds the
/// answer: `nav.showing(...)`, read while the row is being built, so the look
/// of the current row is one ordinary value written on top of its style.
///
/// Shaped like `ListRow`, and for the same reason: what the row IS goes in the
/// initializer, and everything a caller may leave out is a modifier.
struct MenuRow: View {
    /// What the row says.
    private let title: String

    /// What the row does. It may await, though none of the gallery's do:
    /// choosing a section is an assignment.
    private let action: EventHandler

    /// The picture at the head of it - a file in Resources/Images, in both
    /// themes.
    private var picture: ImageSource = ""

    /// Whether this is the section showing now.
    private var isCurrent = false

    /// Which kind of device this is: a touch screen's rows stand taller.
    @Environment(\.device) private var device

    /// - Parameters:
    ///   - title: What the row says.
    ///   - action: What tapping it does.
    init(_ title: String, action: @escaping EventHandler) {
        self.title = title
        self.action = action
    }

    /// The picture at the head of the row, in both themes. A row that names
    /// none leaves the space out - see the note in the body.
    func icon(_ value: ImageSource) -> Self {
        var copy = self
        copy.picture = value
        return copy
    }

    /// Says this is the section showing now, which is what makes it read as
    /// current. The row that performs an ACT - "Surprise me" - never is.
    func current(_ value: Bool) -> Self {
        var copy = self
        copy.isCurrent = value
        return copy
    }

    /// A button, its picture and caption its content.
    var body: some View {
        let current = self.isCurrent
        let (title, picture) = (self.title, self.picture)
        // A finger takes the taller row a phone's own menus have; a pointer, a
        // desktop sidebar's.
        let touch = device.info.formFactor != .desktop

        // The style says what a row is; the fill under it says what the CURRENT
        // one is. A control's own value wins over its style, per property,
        // which is what lets one style serve both.
        return Button(title, policy: .ignoreWhileRunning, action: action)
            .style(.menuRow)
            .background(current ? Palette.currentRow : .transparent)
            .accessibilityIdentifier(handle("menu", title))
            .content {
                HStack {
                    // Hidden rather than absent where a row has no picture: an
                    // invisible view is not measured, so the caption starts at
                    // the edge instead of after a gap - which is what a row
                    // somewhere other than the menu wants. See the Search sample.
                    Image(picture)
                        .width(20)
                        .height(20)
                        .isVisible(!picture.isEmpty)
                        .verticalAlignment(.center)

                    Text(title)
                        .style(.menuRowText)
                }
                .spacing(touch ? 14 : 10)
                .padding(horizontal: touch ? 18 : 10, vertical: touch ? 13 : 8)
            }
    }
}
