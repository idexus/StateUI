// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A SearchField: UIKit's own search field, its return key a search. The user's words are reported; the program's
/// are only written.
@MainActor
final class UIKitSearchFieldView: UISearchTextField, UIKitTextInputView {
    let typing = UIKitTypingDelegate()
    let outline = UIKitFieldOutline()

    init() {
        super.init(frame: .zero)
        font = .stateUI(TextLook())
        adjustsFontForContentSizeCategory = true
        setReturnKey(InputTraits.submitLabel(nil, searching: true))
        hearTyping()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        outline.draw(on: self, ownRadius: 0)
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let fitted = super.sizeThatFits(size)
        return CGSize(width: leastWidth(own: fitted.width), height: fitted.height)
    }

    override var intrinsicContentSize: CGSize {
        let own = super.intrinsicContentSize
        return CGSize(width: leastWidth(own: own.width), height: own.height)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitSearchFieldView is made in code")
    }

    func setLook(_ look: TextLook) {
        font = .stateUI(look, in: traitCollection)
        adjustsFontForContentSizeCategory = look.scales
        textColor = look.color.flatMap(UIColor.init(stateUI:)) ?? .label
    }
}
#endif
