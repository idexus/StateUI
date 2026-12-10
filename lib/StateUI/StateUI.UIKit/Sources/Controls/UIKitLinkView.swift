// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A link: UIKit has no control of its own for one, so a plain button whose words stand underlined in the system's
/// link color - or the color the tree gives them - a link to VoiceOver.
/// Design: docs/design/platforms/uikit/controls.md#a-link
@MainActor
final class UIKitLinkView: UIButton {
    /// What a tap does: the host layer opens the link's address.
    var onClicked: (() -> Void)?

    /// The words, and the color they stand in; nil for the system's link color.
    private var words = ""
    private var color: UIColor?

    /// The layout its content stands in, in place of its words; nil for a link made for its words.
    /// Design: docs/design/host/tree.md#a-controls-content
    let contentLayout: UIKitSingleChildView?

    /// A link; `holdsContent` makes it for the views it stands in place of its words, a tap on them its own.
    init(holdsContent: Bool = false) {
        contentLayout = holdsContent ? UIKitSingleChildView() : nil
        super.init(frame: .zero)
        if let contentLayout {
            contentLayout.isUserInteractionEnabled = false
            addSubview(contentLayout)
        }
        var plain = UIButton.Configuration.plain()
        plain.contentInsets = .zero
        configuration = plain
        accessibilityTraits = .link
        addAction(UIAction { [weak self] _ in self?.onClicked?() }, for: .primaryActionTriggered)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitLinkView is made in code")
    }

    /// Its words, in `color` - the system's link color where nil - underlined; grayed by the button while it cannot
    /// be chosen.
    func show(_ text: String, color: UIColor?) {
        words = text
        self.color = color
        var title = AttributedString(text)
        title.uiKit.underlineStyle = .single
        // Holding content it shows that in place of its words, which name it still.
        configuration?.attributedTitle = contentLayout == nil ? title : nil
        configuration?.baseForegroundColor = color ?? .link
        accessibilityLabel = text
    }

    /// The words it shows.
    var wordsForTesting: String { words }

    /// Stands `item` as its content, laid out in `direction`; nil stands none.
    func setContent(_ item: UIKitLayoutChild?, direction: LayoutDirection) {
        guard let contentLayout else { return }
        contentLayout.direction = direction
        contentLayout.setItems(item.map { [$0] } ?? [])
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        guard let contentLayout else { return super.sizeThatFits(size) }
        let width = size.width < .greatestFiniteMagnitude ? Double(size.width) : nil
        let content = contentLayout.measuredSize(width: width)
        return CGSize(width: content.width, height: content.height)
    }

    override var intrinsicContentSize: CGSize {
        contentLayout == nil ? super.intrinsicContentSize
            : sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: 0))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        contentLayout?.frame = bounds
    }
}
#endif
