// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A native button that stays pressed while it is on - a toggle's form on a toolbar: the system's own button that
/// changes its selection as its action, its words its title, its picture its state's, standing in a button's box;
/// the program's writes report nothing.
/// Design: docs/design/views/controls.md#a-toggles-form
@MainActor
final class UIKitToggleButtonView: UIButton {
    /// What the view does when the user turned it.
    var onToggled: ((Bool) -> Void)?

    /// Whether it is on, as the tree last said or the user turned it.
    var isOn: Bool { isSelected }

    private var words = ""

    /// What it shows of its words and pictures, on and off.
    private var face = ToggleFace<UIImage>(said: nil, form: .button, hasText: false)

    /// Its own box, on its configuration as a button's, and the face it stands in: UIKit's gray one, selected in its
    /// tint, where the tree paints none; the tree's alone else.
    private var box = UIKitButtonBox()
    private var buttonFace = ButtonFace(background: nil, stroke: nil)

    /// The side of its words its picture stands on, and the room between them.
    private var side = IconSide.start
    private var spacing: Double?

    /// The layout its content stands in, in place of its words and picture; nil for a button made for its words.
    /// Design: docs/design/host/tree.md#a-controls-content
    let contentLayout: UIKitSingleChildView?

    /// A toggle's button; `holdsContent` makes it for the views it stands in place of its words and picture.
    init(holdsContent: Bool = false) {
        contentLayout = holdsContent ? UIKitSingleChildView() : nil
        super.init(frame: .zero)
        if let contentLayout {
            contentLayout.isUserInteractionEnabled = false
            addSubview(contentLayout)
        }
        configuration = .gray()
        changesSelectionAsPrimaryAction = true
        addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.showFace()
            self.onToggled?(self.isSelected)
        }, for: .primaryActionTriggered)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitToggleButtonView is made in code")
    }

    /// Its box - a fill, an outline and the shape both follow - and the face it stands in.
    func setBox(fill: MemberValue?, stroke: MemberValue?, width: Double?, shape: MemberValue?, face: ButtonFace) {
        guard let standing = configuration else { return }
        let own = face.isPlatforms ? UIButton.Configuration.gray() : .plain()
        var next = face.isPlatforms == buttonFace.isPlatforms ? standing : UIKitButtonBox.rebased(standing, on: own)
        buttonFace = face
        box.dress(&next, own: own, fill: fill, stroke: stroke, width: width, shape: shape, in: bounds)
        if next != configuration { configuration = next }
    }

    /// The room between its edge and what it shows, as a button's; nil the platform's.
    func setPadding(_ insets: Insets?) {
        let own = buttonFace.isPlatforms ? UIButton.Configuration.gray() : .plain()
        configuration?.contentInsets = insets.map {
            NSDirectionalEdgeInsets(top: $0.top, leading: $0.start, bottom: $0.bottom, trailing: $0.end)
        } ?? own.contentInsets
    }

    /// The side of its words its picture stands on, and the room between them; nil the platform's.
    func setPlacement(side: IconSide, spacing: Double?) {
        self.side = side
        self.spacing = spacing
        showFace()
    }

    /// Its words, its title where they stand in sight, naming it either way; the picture of the state it stands in.
    private func showFace() {
        let shown = face.shown(isOn: isSelected)
        // Holding content it shows that in place of its words and picture, which name it still.
        configuration?.title = words.isEmpty || !shown.text || contentLayout != nil ? nil : words
        configuration?.image = contentLayout == nil ? shown.picture : nil
        configuration?.imagePlacement = UIKitButtonView.placement(of: side)
        configuration?.imagePadding = spacing ?? 8
        accessibilityLabel = words.isEmpty ? nil : words
    }

    /// Stands `item` as its content, laid out in `direction`; nil stands none.
    func setContent(_ item: UIKitLayoutChild?, direction: LayoutDirection) {
        guard let contentLayout else { return }
        contentLayout.direction = direction
        contentLayout.setItems(item.map { [$0] } ?? [])
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }

    /// The room round its content: its configuration's insets.
    private var contentInsets: UIEdgeInsets {
        let insets = configuration?.contentInsets ?? .zero
        let leftToRight = effectiveUserInterfaceLayoutDirection != .rightToLeft
        return UIEdgeInsets(
            top: insets.top, left: leftToRight ? insets.leading : insets.trailing, bottom: insets.bottom,
            right: leftToRight ? insets.trailing : insets.leading)
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        guard let contentLayout else { return super.sizeThatFits(size) }
        let room = contentInsets
        let width = size.width < .greatestFiniteMagnitude ? Double(max(0, size.width - room.left - room.right)) : nil
        let content = contentLayout.measuredSize(width: width)
        return CGSize(width: content.width + room.left + room.right, height: content.height + room.top + room.bottom)
    }

    override var intrinsicContentSize: CGSize {
        contentLayout == nil ? super.intrinsicContentSize
            : sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: 0))
    }

    /// Rounds the box's corners as its outline says in the button's bounds.
    override func layoutSubviews() {
        super.layoutSubviews()
        contentLayout?.frame = bounds.inset(by: contentInsets)
        guard let radius = box.cornerRadius(in: bounds), configuration?.background.cornerRadius != radius else { return }
        configuration?.background.cornerRadius = radius
    }
}

extension UIKitToggleButtonView: UIKitToggling {
    var form: ToggleForm { .button }

    func setOn(_ on: Bool) {
        isSelected = on
        showFace()
    }

    func turnAsTheUser() {
        isSelected.toggle()
        showFace()
        onToggled?(isSelected)
    }

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
    }

    func setTint(_ color: UIColor?) {
        tintColor = color
    }

    /// Its words and their look; its picture stands in their color where one is written, as a button's does.
    func setWords(_ text: String, look: TextLook) {
        words = text
        face.hasText = !text.isEmpty
        configuration?.titleTextAttributesTransformer = look.titleTransformer(color: tintColor)
        let color = look.color.flatMap(UIColor.init(stateUI:))
        configuration?.imageColorTransformer = color.map { color in UIConfigurationColorTransformer { _ in color } }
        showFace()
    }

    func setFace(_ face: ToggleFace<UIImage>) {
        self.face = face
        self.face.hasText = !words.isEmpty
        showFace()
    }
}

#endif
