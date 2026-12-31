// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension UIKitRegistrations {
    /// A Button: its words and their look, an icon beside them, the box behind them and the room inside it; the
    /// user's tap as its click, and the press as it goes down and is let go.
    static func buttons(_ registry: Registry<UIView>) {
        registry.add(ButtonContract.self, create: { reports in
            let button = UIKitButtonView(
                kind: ButtonForm.made(reports.made), holdsContent: ControlContent.shows(made: reports.made))
            button.onClicked = { reports.raise(ClickElementContract.clicked) }
            button.onPressed = { reports.raise(PressElementContract.pressed) }
            button.onReleased = { reports.raise(PressElementContract.released) }
            return button
        }, members: { button in
            button.applies(TextMembers.members) { view, values in
                if let words = TextMembers.words(values) { view.setText(words) }
                if let look = TextMembers.look(values) {
                    view.setLook { $0.adopt(fontAndColorOf: look) }
                }
                if values.changed(PaddingElementContract.padding) {
                    view.setPadding(values[PaddingElementContract.padding])
                }
            }
            button.property(EnabledElementContract.isEnabled) { view, enabled in view.isEnabled = enabled ?? true }
            button.property(LetterSpacingElementContract.letterSpacing) { view, spacing in
                view.setLook { $0.letterSpacing = spacing ?? 0 }
            }
            button.applies(
                IconElementContract.icon, IconPlacementElementContract.iconSide, IconPlacementElementContract.iconSpacing, IconPlacementElementContract.iconSize,
                ContentModeElementContract.contentMode, TextAndIconElementContract.shows) { view, values in
                let aspect = values[ContentModeElementContract.contentMode] ?? .fit
                let icon = HostPicture(values[IconElementContract.icon], dark: false).flatMap(UIKitRuntime.image).map {
                    image in PictureArithmetic.iconRoom(values[IconPlacementElementContract.iconSize]).map { Self.fitted(image, in: $0, aspect) }
                        ?? image
                }
                // A button's words are its face, always written.
                let shown = TextAndIconArithmetic.shown(
                    values[TextAndIconElementContract.shows], hasText: true, hasPicture: icon != nil, onABar: false)
                view.setIcon(
                    shown.icon ? icon : nil, side: .standing(values[IconPlacementElementContract.iconSide]),
                    spacing: values[IconPlacementElementContract.iconSpacing], showsWords: shown.text)
            }
            // The box, and the role's look where the tree draws nothing of its own: the main action filled in the
            // tint, a destructive one's words in the system's red.
            button.applies(
                BackgroundElementContract.background, BorderElementContract.stroke, BorderElementContract.lineWidth,
                BorderElementContract.shape, ButtonContract.role, TextColorElementContract.textColor) { view, values in
                let background = HostMaterial(values[BackgroundElementContract.background]?.memberValue).painted
                let look = ButtonRoleLook(
                    values[ButtonContract.role], fills: background != nil,
                    colorsWords: values[TextColorElementContract.textColor] != nil)
                view.setBox(
                    background: background,
                    stroke: values[BorderElementContract.stroke]?.memberValue,
                    width: values[BorderElementContract.lineWidth],
                    shape: values[BorderElementContract.shape]?.memberValue,
                    accent: look.fillsInAccent)
                view.setCriticalWords(look.wordsInCritical)
            }
            button.property(LineBreakElementContract.lineBreak) { view, breaking in view.setLineBreak(breaking ?? .wordWrap) }
            // UIKit's own role; its key is the window root's (`KeyboardShortcuts.pressing`).
            button.property(ButtonContract.role) { view, role in
                view.role = switch role {
                case .primary: .primary
                case .cancel: .cancel
                case .destructive: .destructive
                case .normal, nil: .normal
                }
            }
            // Its form is read as it is made, and its address is the host layer's to open as it is chosen.
            button.property(ButtonContract.kind) { _, _ in }
            button.property(ButtonContract.address) { _, _ in }
            button.declares(ClickElementContract.clicked)
            button.declares(PressElementContract.pressed)
            button.declares(PressElementContract.released)
        })
    }

    /// `image` standing in `room`: a picture that size, `image` placed in it as `aspect` says - a template, tinted as
    /// the button's words are, stays one; a symbol is one unless it says otherwise.
    static func fitted(_ image: UIImage, in room: Size, _ aspect: ContentMode) -> UIImage {
        let place = PictureArithmetic.place(
            Size(width: Double(image.size.width), height: Double(image.size.height)), in: room, aspect: aspect)
        let template = image.renderingMode == .alwaysTemplate || image.renderingMode == .automatic && image.isSymbolImage
        let sized = UIGraphicsImageRenderer(size: CGSize(width: room.width, height: room.height)).image { _ in
            image.draw(in: CGRect(x: place.x, y: place.y, width: place.width, height: place.height))
        }.withRenderingMode(template ? .alwaysTemplate : image.renderingMode)
        sized.accessibilityIdentifier = image.accessibilityIdentifier
        return sized
    }
}
#endif
