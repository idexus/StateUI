// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A Button: UIKit's own, its configuration what the tree says - its caption and their look, an icon beside it, the
/// box behind them and the room inside it; a tap is its click, and the press is heard as it goes down and is let go.
@MainActor
final class UIKitButtonView: UIButton {
    /// What the button does when the user taps it, and as a press goes down and is let go.
    var onClicked: (() -> Void)?
    var onPressed: (() -> Void)?
    var onReleased: (() -> Void)?

    private var look = TextLook()

    /// The form it is made in: UIKit's button, or a link - UIKit has no control of its own for one, so the plain
    /// button with no room of its own, its words underlined in the system's link color, a link to VoiceOver.
    /// Design: docs/design/platforms/uikit/controls.md#a-link
    let kind: ButtonKind

    /// The room a button of this form keeps where the tree gives none: the plain button's, and none around a link.
    private var ownPadding: NSDirectionalEdgeInsets {
        kind == .link ? .zero : UIButton.Configuration.plain().contentInsets
    }

    /// The room between the button's edge and what it shows, as the tree gives it.
    private lazy var padding = ownPadding

    /// The arrow of a button holding a menu: a split button's at its trailing edge set off by a line, opening the
    /// menu; a mark after the words of a button whose tap opens it. Nil for a plain button.
    private var arrow: Arrow? {
        didSet { arrow?.button.isEnabled = isEnabled }
    }

    /// Whether the button takes the user's touch - a split button's arrow with it, as a screen reader hears it too.
    override var isEnabled: Bool {
        didSet { arrow?.button.isEnabled = isEnabled }
    }

    /// An arrow pointing down, a button of UIKit's own, and the line setting a split button's apart.
    private struct Arrow {
        let button: UIButton
        let line: UIView
        var splits: Bool
    }

    /// How wide a split button's arrow stands, and how wide the mark after the words, a gap before it.
    private static let arrowWidth: CGFloat = 32
    private static let markWidth: CGFloat = 12
    private static let markGap: CGFloat = 6

    /// The layout its content stands in, in place of its words and picture; nil for a button made for its words.
    /// Design: docs/design/host/tree.md#a-controls-content
    let contentLayout: UIKitSingleChildView?

    /// A button in the form `kind` says; `holdsContent` makes it for the views it stands in place of its words.
    init(kind: ButtonKind = .button, holdsContent: Bool = false) {
        self.kind = kind
        contentLayout = holdsContent ? UIKitSingleChildView() : nil
        super.init(frame: .zero)
        if let contentLayout {
            // The hand on its content is the button's.
            contentLayout.isUserInteractionEnabled = false
            addSubview(contentLayout)
        }
        var plain = UIButton.Configuration.plain()
        if kind == .link {
            plain.contentInsets = .zero
            plain.baseForegroundColor = .link
            accessibilityTraits = .link
        }
        configuration = plain
        followTextSize()
        addAction(UIAction { [weak self] _ in self?.onClicked?() }, for: .primaryActionTriggered)
        addAction(UIAction { [weak self] _ in self?.onPressed?() }, for: .touchDown)
        addAction(UIAction { [weak self] _ in self?.onReleased?() }, for: [.touchUpInside, .touchUpOutside, .touchCancel])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitButtonView is made in code")
    }

    /// The button's words, and whether they stand beside its picture: out of sight, they name it to VoiceOver
    /// through the host layer's words (`AccessibilityDescription`).
    private var words = ""
    private var showsWords = true

    /// The words shown before the tree's last ones.
    private var formerWords: String?

    /// The size of new words the button holds back while its box grows to hold them, its former ones shown; nil
    /// shows the tree's and forgets the former. Design: docs/design/host/motion.md#words-on-the-way
    var heldWords: Size? {
        didSet {
            if heldWords == nil { formerWords = nil }
            showWords()
        }
    }

    /// The button's words; new ones while some are held back show at once.
    func setText(_ text: String) {
        let former = words
        words = text
        if text != former, heldWords != nil {
            heldWords = nil
        } else {
            if text != former { formerWords = former }
            showWords()
        }
        showLook()
    }

    private func showWords() {
        let shown = heldWords == nil ? words : formerWords ?? words
        // A button holding content stands it in place of its words, which the host layer names it by.
        let title = shown.isEmpty || !showsWords || contentLayout != nil ? nil : shown
        if configuration?.title != title { configuration?.title = title }
    }

    /// Whether the words stand in sight.
    var showsWordsForTesting: Bool { configuration?.title != nil }

    /// Changes the words' look; what it leaves unsaid is the button's own.
    func setLook(_ change: (inout TextLook) -> Void) {
        change(&look)
        showLook()
    }

    /// The icon, where it stands beside the words, the room between them, and whether the words stand beside it.
    func setIcon(_ icon: UIImage?, side: IconSide, spacing: Double?, showsWords: Bool) {
        configuration?.image = contentLayout == nil ? icon : nil
        self.showsWords = showsWords
        showWords()
        configuration?.imagePlacement = Self.placement(of: side)
        configuration?.imagePadding = spacing ?? 8
    }

    /// Where a button's picture stands of its words, on `side` of them.
    static func placement(of side: IconSide) -> NSDirectionalRectEdge {
        switch side {
        case .start: .leading
        case .top: .top
        case .end: .trailing
        case .bottom: .bottom
        }
    }

    /// The button's own box, on its configuration.
    private var box = UIKitButtonBox()

    /// Whether the button wears UIKit's filled configuration - the main action's - rather than its plain one.
    private var filled = false

    /// What fills the button's box, its outline and its shape (`UIKitButtonBox`): UIKit's own capsule makes a button
    /// showing a picture alone a circle, whatever its padding, so a capsule is the box's. What the tree leaves unsaid
    /// is the platform's own button's - filled in the tint where `accent`, plain else: an empty fill there is the tint's.
    func setBox(background: MemberValue?, stroke: MemberValue?, width: Double?, shape: MemberValue?, accent: Bool = false) {
        wear(filled: accent)
        guard var next = configuration else { return }
        box.dress(
            &next, own: accent ? .filled() : .plain(), fill: background, stroke: stroke, width: width, shape: shape,
            in: bounds)
        if next != configuration { configuration = next }
    }

    /// Wears UIKit's filled configuration or its plain one, keeping all the button set on the other.
    private func wear(filled: Bool) {
        guard filled != self.filled, let standing = configuration else { return }
        self.filled = filled
        configuration = UIKitButtonBox.rebased(standing, on: filled ? .filled() : .plain())
    }

    /// Stands the words in the system's red, as UIKit marks an action that destroys something, or in the
    /// configuration's own color.
    func setCriticalWords(_ critical: Bool) {
        let words: UIColor? = critical ? .systemRed : kind == .link ? .link : nil
        if configuration?.baseForegroundColor != words { configuration?.baseForegroundColor = words }
    }

    /// Rounds the box's corners as its outline says in the button's bounds.
    private func roundCorners() {
        guard let radius = box.cornerRadius(in: bounds), configuration?.background.cornerRadius != radius else { return }
        configuration?.background.cornerRadius = radius
    }

    /// The room between the button's edge and what it shows.
    func setPadding(_ insets: Insets?) {
        padding = insets.map {
            NSDirectionalEdgeInsets(top: $0.top, leading: $0.start, bottom: $0.bottom, trailing: $0.end)
        } ?? ownPadding
        showPadding()
    }

    /// Offers `menu` as `opening` says: opened by a tap, an arrow pointing down after the words where `showsArrow`;
    /// by a split button's arrow, the tap the button's own; or held, as UIKit opens a button's menu, no arrow.
    /// Design: docs/design/platforms/uikit/controls.md#a-buttons-menu
    func offer(_ menu: UIMenu?, opening: MenuOpening, showsArrow: Bool) {
        let opensOnTap = opening == .click
        self.menu = opening == .click || opening == .longPress ? menu : nil
        showsMenuAsPrimaryAction = opensOnTap && menu != nil
        if let menu, opening == .arrow || opensOnTap && showsArrow {
            var arrow = self.arrow ?? makeArrow()
            arrow.splits = !opensOnTap
            arrow.button.menu = opensOnTap ? nil : menu
            arrow.button.isUserInteractionEnabled = !opensOnTap
            arrow.button.isAccessibilityElement = !opensOnTap
            arrow.line.isHidden = opensOnTap
            self.arrow = arrow
            setNeedsLayout()
        } else if let arrow {
            arrow.button.removeFromSuperview()
            arrow.line.removeFromSuperview()
            self.arrow = nil
        }
        showPadding()
        showLook()
    }

    /// The menu the button offers - opened by its tap or held, or by a split button's arrow; nil for none.
    var offeredMenu: UIMenu? {
        menu ?? arrow?.button.menu
    }

    /// Whether the button shows the arrow pointing down after its words, its tap opening the menu.
    var showsMenuMark: Bool {
        arrow.map { !$0.splits } ?? false
    }

    /// A split button's arrow: a chevron opening the menu with a tap, and the line setting it off.
    private func makeArrow() -> Arrow {
        var face = UIButton.Configuration.plain()
        face.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(scale: .small))
        face.contentInsets = .zero
        let button = UIButton(configuration: face)
        button.showsMenuAsPrimaryAction = true
        button.accessibilityLabel = ButtonMenu.arrowWords(for: .arrow)
        let line = UIView()
        line.isUserInteractionEnabled = false
        addSubview(line)
        addSubview(button)
        return Arrow(button: button, line: line, splits: true)
    }

    /// Rounds the box's corners, and stands a split button's arrow at the trailing edge, the whole height, and its
    /// line beside it; a mark inside the padding after the words.
    override func layoutSubviews() {
        super.layoutSubviews()
        roundCorners()
        placeContent()
        guard let arrow else { return }
        let leading = effectiveUserInterfaceLayoutDirection == .rightToLeft
        guard arrow.splits else {
            let width = Self.markWidth
            let edge = leading ? padding.trailing : bounds.width - padding.trailing - width
            arrow.button.frame = CGRect(x: edge, y: 0, width: width, height: bounds.height)
            return
        }
        let width = Self.arrowWidth
        arrow.button.frame = CGRect(x: leading ? 0 : bounds.width - width, y: 0, width: width, height: bounds.height)
        let thickness = 1 / max(traitCollection.displayScale, 1)
        let inset = (bounds.height / 4).rounded()
        arrow.line.frame = CGRect(
            x: leading ? width : bounds.width - width - thickness, y: inset,
            width: thickness, height: max(bounds.height - 2 * inset, 0))
    }

    /// The room inside the button, a split button's arrow kept clear of its words.
    private func showPadding() {
        var room = padding
        if let arrow { room.trailing += arrow.splits ? Self.arrowWidth : Self.markWidth + Self.markGap }
        configuration?.contentInsets = room
        if contentLayout != nil {
            invalidateIntrinsicContentSize()
            setNeedsLayout()
        }
    }

    /// The room between the button's edges and its content: its padding and its arrow's.
    var contentRoom: NSDirectionalEdgeInsets {
        configuration?.contentInsets ?? padding
    }

    /// How the words break.
    func setLineBreak(_ breaking: LineBreak) {
        configuration?.titleLineBreakMode = switch breaking {
        case .noWrap: .byClipping
        case .wordWrap: .byWordWrapping
        case .characterWrap: .byCharWrapping
        case .headTruncation: .byTruncatingHead
        case .tailTruncation: .byTruncatingTail
        case .middleTruncation: .byTruncatingMiddle
        }
    }

    private func showLook() {
        let written = look.titleTransformer(color: tintColor)
        // A link's words stand underlined, whatever look the tree gives them.
        configuration?.titleTextAttributesTransformer = kind == .link
            ? UIConfigurationTextAttributesTransformer { incoming in
                var outgoing = written(incoming)
                outgoing.uiKit.underlineStyle = .single
                return outgoing
            }
            : written
        // An icon is drawn in the words' color where the tree writes one, with words or alone; so is the arrow.
        let words = look.color.flatMap(UIColor.init(stateUI:))
        configuration?.imageColorTransformer = words.map { color in UIConfigurationColorTransformer { _ in color } }
        guard let arrow else { return }
        arrow.button.configuration?.baseForegroundColor = words
        arrow.line.backgroundColor = (words ?? tintColor).withAlphaComponent(0.35)
    }
}
#endif
