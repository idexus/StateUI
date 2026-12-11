// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A WinUI `Button`: its caption and its picture, its look, whether it takes a press, and the click it raises.
/// Design: docs/design/platforms/winui/controls.md#a-button
@MainActor
final class WinUIButtonView: WinUIView {
    /// The role the tree gave the button; nil for none.
    private(set) var role: ButtonRole?

    /// What the button stands for: the window's main action wears WinUI's accent style. WinUI has no look for the way
    /// out or for a destructive action.
    func setRole(_ role: ButtonRole?) {
        guard role != self.role else { return }
        self.role = role
        stateui_winui_button_set_accent(handle, role == .primary)
    }

    /// Stands the words in the theme's critical color, as WinUI marks a destructive entry, or in the button's own.
    func setCritical(_ critical: Bool) {
        stateui_winui_button_set_critical(handle, critical)
    }

    /// Whether the words stand in the theme's critical color.
    var isCritical: Bool { stateui_winui_button_critical(handle) }

    override var takesDirection: Bool { true }

    /// What the button does when the user clicks it, holds it down and lets it go.
    var onClicked: (() -> Void)?
    var onPressed: (() -> Void)?
    var onReleased: (() -> Void)?

    /// What the button shows, as it was last written, and the height its picture beside the words was bounded to.
    private var shown: Shown?
    private var bounded: Double?
    private var words = ""
    private var look = Shown()

    /// The caption shown before the tree's last one, and the caption written last.
    private var formerWords: String?
    private var written: String?

    /// How the button opens its menu, which WinUI makes a control of its own of.
    let opening: MenuOpening

    /// The form it is made in: WinUI's `Button`, or its `HyperlinkButton` holding no address.
    /// Design: docs/design/platforms/winui/controls.md#a-link
    let kind: ButtonKind

    /// A button - or, holding a menu, WinUI's DropDownButton opening it where it shows its arrow, a Button opening its
    /// flyout where it shows none, its SplitButton, its click its own and its menu behind the arrow, or a Button
    /// holding it as its context menu: press and hold, or the mouse's other button.
    /// Design: docs/design/platforms/winui/controls.md#a-buttons-menu
    init(
        kind form: ButtonKind = .button, menu opening: MenuOpening = .none, showsArrow: Bool = false,
        holdsContent: Bool = false
    ) {
        self.opening = opening
        // WinUI's `HyperlinkButton` is a button whose click is its own: one opening a menu by it is none.
        let form = ButtonForm.form(form, opening: opening)
        self.kind = form
        contentLayout = holdsContent ? WinUISingleChildView() : nil
        let kind: StateUIButtonKind = switch opening {
        case .arrow: .split
        case .click where showsArrow: .dropDown
        case .none, .click, .longPress: form == .link ? .link : .button
        }
        super.init { number in stateui_winui_button_make(number, kind) }
        if let contentLayout { stateui_winui_button_set_view(handle, contentLayout.handle) }
    }

    /// The layout its content stands in - the button's own `Content` - in place of its words and picture; nil for
    /// a button made for its words.
    /// Design: docs/design/platforms/winui/controls.md#a-buttons-content
    let contentLayout: WinUISingleChildView?

    /// The menu a button holding one opens, or holds as its context menu; its items' actions are the view's.
    func setMenu(_ menu: WinUIMenu) {
        switch opening {
        case .none: return
        case .longPress: setContextMenu(menu)
        case .click, .arrow:
            menuActions = menu.actions
            menu.relayed { stateui_winui_button_set_menu(handle, number, $0, $1, $2, $3, $4, $5, $6, $7, $8, $9) }
        }
    }

    /// The caption; a new one while one is held back shows at once.
    func setText(_ text: String) {
        let former = words
        words = text
        if text != former, heldWords != nil { return heldWords = nil }
        if text != former { formerWords = former }
        show()
    }

    /// The caption held back's former one while the box grows, else the tree's.
    /// Design: docs/design/host/motion.md#words-on-the-way
    override func holdWords(_ holding: Bool) {
        if !holding { formerWords = nil }
        if inSight != written { show() }
    }

    /// The caption in sight: the former one while new words are held back.
    private var inSight: String {
        guard showsWords else { return "" }
        return heldWords == nil ? words : formerWords ?? words
    }

    /// Whether the caption stands beside the picture: out of sight, it names the button to Narrator through the host
    /// layer's words (`AccessibilityDescription`).
    private var showsWords = true

    /// The picture beside the caption - the files it may stand in (`PictureArithmetic.files`), none for none -
    /// where it stands, how far from the words (nil for WinUI's own gap), the square it stands in where a size is
    /// written, how it fills the button alone, and whether the caption stands beside it.
    func setIcon(
        _ icon: [String], side: IconSide, spacing: Double?, size: Double? = nil, aspect: ContentMode, showsWords: Bool
    ) {
        self.showsWords = showsWords
        look.icon = icon
        look.side = side
        look.spacing = spacing
        look.size = PictureArithmetic.iconRoom(size)?.width
        look.aspect = aspect
        show()
    }

    /// How a caption too long for the button breaks; nil for WinUI's own, one line.
    func setLineBreak(_ lineBreak: LineBreak?) {
        look.lineBreak = lineBreak
        show()
    }

    /// Writes what the button shows: all of it where its shape changed, else the words in their place; a caption
    /// breaking otherwise is measured again.
    private func show() {
        // A button holding content stands it in place of its words, which the host layer names it by.
        guard contentLayout == nil else { return }
        let inSight = self.inSight
        written = inSight
        var next = look
        next.hasWords = !inSight.isEmpty
        guard next != shown else {
            stateui_winui_button_set_words(handle, inSight)
            return
        }
        let breaksAnew = shown != nil && next.lineBreak != shown?.lineBreak
        shown = next
        bounded = nil
        stateui_winui_button_set_content(
            handle, inSight, WinUIStrings.lines(next.icon), next.side.rawValue, next.spacing ?? -1,
            next.aspect.rawValue, next.size ?? -1, next.lineBreak?.wraps ?? false, next.lineBreak?.truncates ?? false)
        // The words shown anew are WinUI's anew: they take what the button says of assistive technology meeting them.
        if let accessibility { setAccessibility(accessibility) }
        if breaksAnew { measureAgain() }
    }

    /// A picture alone stands at its own size, whatever the room offered: the box filling the button with it would
    /// grow to any room it is measured in. A caption that never wraps keeps its natural size, as a label's does.
    /// Design: docs/design/platforms/winui/controls.md#a-button
    /// Design: docs/design/platforms/winui/layout.md#measured-every-pass
    override func measure(width: Double?, height: Double?) -> Size {
        // WinUI measures a button holding content by its content: the layout answers its measure with the room its
        // child takes at the width offered.
        if contentLayout != nil { return super.measure(width: width, height: height) }
        if let shown, !shown.hasWords, !shown.icon.isEmpty { return super.measure(width: nil, height: nil) }
        if shown?.lineBreak?.wraps == true { return super.measure(width: width, height: height) }
        return super.measure(width: nil, height: height)
    }

    /// A picture beside the words stands no taller than the button's place leaves it.
    /// Design: docs/design/platforms/winui/controls.md#a-button
    override func layout(_ place: Rect) {
        if let shown, shown.hasWords, !shown.icon.isEmpty, bounded != place.height {
            bounded = place.height
            stateui_winui_button_set_room(handle, place.height)
        }
        super.layout(place)
    }

    /// The shape of what a button shows: whether it has words, and its picture and how it stands.
    private struct Shown: Equatable {
        var hasWords = false
        var icon: [String] = []
        var side = IconSide.start
        var spacing: Double?
        var size: Double?
        var aspect = ContentMode.fit
        var lineBreak: LineBreak?
    }

    /// The caption the button shows now, read back from WinUI.
    var text: String {
        WinUIView.words(of: handle)
    }

    /// What fills the button, its outline and its shape (`WinUIButtonBox`); nil for the platform's own.
    func setLook(background: MemberValue?, stroke: MemberValue?, lineWidth: Double?, shape: MemberValue?) {
        WinUIButtonBox.paint(self, background: background, stroke: stroke, lineWidth: lineWidth, shape: shape)
    }

    override func clicked() {
        onClicked?()
    }

    override func held(_ holding: Bool) {
        (holding ? onPressed : onReleased)?()
    }

    override func detach() {
        super.detach()
        onClicked = nil
        onPressed = nil
        onReleased = nil
    }
}
