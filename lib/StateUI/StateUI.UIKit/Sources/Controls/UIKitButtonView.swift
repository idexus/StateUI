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
        // A button's words stand centered on every line; a link's keep the reading's start.
        plain.titleAlignment = kind == .link ? .automatic : .center
        if kind == .link {
            plain.contentInsets = .zero
            plain.baseForegroundColor = .link
            accessibilityTraits = .link
        }
        configuration = plain
        followTextSize()
        addAction(UIAction { [weak self] _ in self?.tapped() }, for: .primaryActionTriggered)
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

    /// The frame its words stand in while its box travels, in its own coordinates: its content's room reaches it -
    /// insets past its edges where it is wider - so the words are laid out for the box it is bound for, cut to the
    /// box unless the button casts a shadow. Design: docs/design/host/motion.md#words-on-the-way
    var wordsFrame: CGRect? {
        didSet {
            // Given again with each frame of the box's: its reach follows the box's bounds too.
            showPadding()
            clipsToBounds = wordsFrame != nil && layer.shadowOpacity == 0
        }
    }

    /// What the words' frame adds to the content's room on each side: negative where it reaches past the box. On
    /// whole pixels, as UIKit sizes the button - its size less this reach is then its size with none - each taken
    /// toward more room, so the words never stand in less than the frame laid them out for.
    private var framedReach: NSDirectionalEdgeInsets {
        guard let wordsFrame else { return .zero }
        let scale = max(traitCollection.displayScale, 1)
        func pixels(_ value: CGFloat) -> CGFloat { (value * scale).rounded(.down) / scale }
        let (left, right) = (pixels(wordsFrame.minX), pixels(bounds.width - wordsFrame.maxX))
        let rightToLeft = effectiveUserInterfaceLayoutDirection == .rightToLeft
        return NSDirectionalEdgeInsets(
            top: pixels(wordsFrame.minY), leading: rightToLeft ? right : left,
            bottom: pixels(bounds.height - wordsFrame.maxY), trailing: rightToLeft ? left : right)
    }

    /// The reach its insets hold now: a box placed anew is measured before its frame follows it.
    private var appliedReach = NSDirectionalEdgeInsets.zero

    /// UIKit's size for its words offered `size`, as it would stand with no words' frame: the room the frame added
    /// taken back.
    func wordsSizeThatFits(_ size: CGSize) -> CGSize {
        let reach = appliedReach
        let (across, down) = (reach.leading + reach.trailing, reach.top + reach.bottom)
        guard across != 0 || down != 0 else { return super.sizeThatFits(size) }
        let fitted = super.sizeThatFits(CGSize(width: size.width + across, height: size.height + down))
        return CGSize(width: fitted.width - across, height: fitted.height - down)
    }

    /// UIKit's own size for its words, as it would stand with no words' frame.
    var wordsIntrinsicSize: CGSize {
        let reach = appliedReach
        let natural = super.intrinsicContentSize
        return CGSize(width: natural.width - reach.leading - reach.trailing, height: natural.height - reach.top - reach.bottom)
    }

    /// The button's words.
    func setText(_ text: String) {
        words = text
        showWords()
        showLook()
    }

    private func showWords() {
        let shown = words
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
        configuration?.image = icon
        self.showsWords = showsWords
        showWords()
        configuration?.imagePlacement = Self.placement(of: side)
        configuration?.imagePadding = spacing ?? 8
    }

    /// Where a button's picture stands of its words, on `side` of them.
    static func placement(of side: IconSide) -> NSDirectionalRectEdge {
        switch side {
        case .automatic, .start: .leading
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
    func offer(_ menu: UIMenu?, opening: MenuOpening, showsArrow: Bool, dragged: Bool = false) {
        let opensOnTap = opening == .click
        if opensOnTap {
            tapMenu.offer(menu, on: self, dragged: dragged)
        } else {
            tapMenu.offer(nil, on: self, dragged: false)
            self.menu = opening == .longPress ? menu : nil
        }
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
        menu ?? tapMenu.waiting ?? arrow?.button.menu
    }

    /// The menu its tap opens, as the tap ends where the button is dragged.
    private(set) var tapMenu = UIKitTapMenu()

    private func tapped() {
        if !tapMenu.tapped(self) { onClicked?() }
    }

    override func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction, willEndFor configuration: UIContextMenuConfiguration,
        animator: (any UIContextMenuInteractionAnimating)?
    ) {
        super.contextMenuInteraction(interaction, willEndFor: configuration, animator: animator)
        tapMenu.closed(self, animator: animator)
    }

    /// Whether the button shows the arrow pointing down after its words, its tap opening the menu.
    var showsMenuMark: Bool {
        arrow.map { !$0.splits } ?? false
    }

    /// Whether an arrow of its own opens the button's menu, its words doing what the button does.
    var isSplit: Bool { arrow?.splits == true }

    /// A split button's words, as VoiceOver meets them beside its arrow.
    private lazy var splitWords = UIKitSplitWords(of: self)

    override var isAccessibilityElement: Bool {
        get { !isSplit && super.isAccessibilityElement }
        set { super.isAccessibilityElement = newValue }
    }

    override var accessibilityElements: [Any]? {
        get { arrow.flatMap { $0.splits ? [splitWords, $0.button] : nil } ?? super.accessibilityElements }
        set { super.accessibilityElements = newValue }
    }

    /// The room its words stand in, clear of a split button's arrow.
    var wordsRoom: CGRect {
        guard isSplit else { return bounds }
        let leading = effectiveUserInterfaceLayoutDirection == .rightToLeft
        return bounds.inset(by: UIEdgeInsets(top: 0, left: leading ? Self.arrowWidth : 0, bottom: 0, right: leading ? 0 : Self.arrowWidth))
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
        let reach = framedReach
        appliedReach = reach
        (room.top, room.leading, room.bottom, room.trailing) = (
            room.top + reach.top, room.leading + reach.leading, room.bottom + reach.bottom, room.trailing + reach.trailing)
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
