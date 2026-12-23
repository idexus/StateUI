// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A picker offering its values as radio buttons. UIKit has none: a column of its buttons, each marked by a filled
/// circle while selected and an empty one while not, its option's picture before its words, the selected one announced as
/// selected.
/// Design: docs/design/views/controls.md#a-pickers-kind
@MainActor
final class UIKitRadioPickerView: UIStackView, UIKitChoosing {
    var onSelectionChanged: ((Int) -> Void)?
    var onOpened: (() -> Void)?
    var onClosed: (() -> Void)?

    /// The options and the selection as the tree last wrote them (`PickerOptions`).
    private var written = PickerOptions()

    private(set) var selectedIndex: Int?
    private(set) var title: String?
    private var look = TextLook()
    private var tint: UIColor?

    var options: [ShownChoice] { written.options }

    var isEnabled = true {
        didSet { for button in buttons { button.isEnabled = isEnabled } }
    }

    private var buttons: [UIButton] { arrangedSubviews.compactMap { $0 as? UIButton } }

    init() {
        super.init(frame: .zero)
        axis = .vertical
        alignment = .leading
        spacing = 4
    }

    @available(*, unavailable)
    required init(coder: NSCoder) {
        fatalError("UIKitRadioPickerView is made in code")
    }

    /// The column's own size: its buttons' one under another, the widest across - what StateUI's layout measures it
    /// by, where Auto Layout would.
    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let sizes = buttons.map { $0.sizeThatFits(size) }
        return CGSize(
            width: sizes.map(\.width).max() ?? 0,
            height: sizes.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, sizes.count - 1)))
    }

    func setOptions(_ options: [ShownChoice], selectedIndex: Int, writeSelection: Bool, title: String?) {
        let write = written.write(options, selectedIndex: selectedIndex, selectedIndexChanged: writeSelection)
        if let shown = write.options {
            for button in buttons { button.removeFromSuperview() }
            for place in shown.indices {
                let button = UIButton(configuration: .plain(), primaryAction: UIAction { [weak self] _ in
                    self?.userSelected(place)
                })
                button.isEnabled = isEnabled
                addArrangedSubview(button)
            }
            invalidateIntrinsicContentSize()
        }
        if write.writesSelection { self.selectedIndex = write.selectedIndex }
        self.title = title
        mark()
    }

    func userSelected(_ place: Int) {
        guard written.options.indices.contains(place) else { return }
        selectedIndex = place
        mark()
        onSelectionChanged?(place)
    }

    func setLook(_ look: TextLook, alignment: TextAlignment) {
        self.look = look
        self.alignment = switch alignment {
        case .start: .leading
        case .center: .center
        case .end: .trailing
        }
        mark()
    }

    func setTint(_ tint: UIColor?) {
        self.tint = tint
        mark()
    }

    /// Dresses each button: its caption in the picker's look, a filled circle for the one selected and an empty one
    /// for the rest.
    private func mark() {
        for (place, button) in buttons.enumerated() {
            var configuration = button.configuration ?? .plain()
            let on = place == selectedIndex
            configuration.attributedTitle = AttributedString(face(of: written.options[place]))
            configuration.image = UIImage(systemName: on ? "largecircle.fill.circle" : "circle")
            configuration.imagePadding = 8
            configuration.imageColorTransformer = tint.map { tint in UIConfigurationColorTransformer { _ in tint } }
            configuration.titleTextAttributesTransformer = look.titleTransformer(color: .label)
            button.configuration = configuration
            button.accessibilityLabel = written.options[place].words
            button.accessibilityTraits = on ? [.button, .selected] : .button
        }
    }

    /// What a button says beside its circle: its option's picture, standing among its words, then the words that show.
    private func face(of option: ShownChoice) -> NSAttributedString {
        let face = NSMutableAttributedString()
        let picture = option.image(height: UIKitPickerView.pictureHeight, onABar: false)
        let words = option.words(beside: picture != nil)
        if let picture {
            let drawn = NSTextAttachment(image: picture)
            // A symbol stands on the words' line by itself; a picture is stood on it.
            if !picture.isSymbolImage { drawn.bounds = CGRect(origin: CGPoint(x: 0, y: -4), size: picture.size) }
            face.append(NSAttributedString(attachment: drawn))
            if !words.isEmpty { face.append(NSAttributedString(string: "  ")) }
        }
        face.append(NSAttributedString(string: words))
        return face
    }
}
#endif
