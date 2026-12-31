// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension AppKitRegistrations {
    /// The control a user presses: a caption, an icon beside it, and the
    /// three moments of a press.
    ///
    /// The icon is a file NAME, resolved through the picture the host gave the
    /// view, exactly as an `Image`'s is. What is NOT here is the room the
    /// caption is given: a button's padding becomes a size constraint over the
    /// native cell's own measurement, which is the host's arithmetic and not a
    /// value written onto a control.
    static func buttons(_ registry: Registry<NSView>) {
        registry.add(ButtonContract.self, create: { reports in
            // A button holding a menu is made as it opens it from the first; another opening is made again.
            let button = AppKitButtonView(
                kind: ButtonForm.made(reports.made),
                menu: ButtonMenu.opening(made: reports.made), showsArrow: ButtonMenu.showsArrow(made: reports.made),
                holdsContent: ControlContent.shows(made: reports.made))
            button.onClicked = { reports.raise(ClickElementContract.clicked) }
            button.onPressed = { reports.raise(PressElementContract.pressed) }
            button.onReleased = { reports.raise(PressElementContract.released) }
            return button
        }, members: { button in
            button.property(IconPlacementElementContract.iconSpacing) { view, spacing in
                (view.cell as? AppKitButtonCell)?.iconSpacing = spacing
            }
            button.applies(
                TextElementContract.text, TextualElementContract.textCase, IconElementContract.icon,
                IconPlacementElementContract.iconSide, IconPlacementElementContract.iconSize, ContentModeElementContract.contentMode,
                LineBreakElementContract.lineBreak,
                TextColorElementContract.textColor, BackgroundElementContract.background, BorderElementContract.shape,
                BorderElementContract.stroke, BorderElementContract.lineWidth, EnabledElementContract.isEnabled,
                FontElementContract.fontFamily, FontElementContract.fontSize, FontElementContract.fontAttributes,
                FontElementContract.fontWeight, FontElementContract.textRole,
                LetterSpacingElementContract.letterSpacing,
                ButtonContract.role, TextAndIconElementContract.shows) { view, values in
                // Each value is read into a name of its own: twelve arguments
                // of `flatMap` and `??` in one call is more than the type
                // checker will take.
                let caption = (values[TextualElementContract.textCase] ?? .none)
                    .applied(to: values[TextElementContract.text] ?? "")
                let source = HostPicture(values[IconElementContract.icon], dark: false)
                let aspect = values[ContentModeElementContract.contentMode] ?? .fit
                let icon: NSImage? = source.flatMap { view.picture?($0) }.map { image in
                    PictureArithmetic.iconRoom(values[IconPlacementElementContract.iconSize]).map { Self.fitted(image, in: $0, aspect) }
                        ?? image
                }
                // Words left out of sight stay the title, which names the button to assistive technology; a picture
                // left out stands nowhere.
                let shown = TextAndIconArithmetic.shown(
                    values[TextAndIconElementContract.shows], hasText: !caption.isEmpty, hasPicture: icon != nil,
                    onABar: false)
                let alone = caption.isEmpty || !shown.text
                let position: NSControl.ImagePosition = alone ? .imageOnly
                    : shown.icon ? Self.imagePosition(.standing(values[IconPlacementElementContract.iconSide])) : .noImage
                // Beside words a picture stands at its own size, smaller where the button is; so does an icon alone.
                let scaling: NSImageScaling = if alone, case .icon? = source {
                    .scaleProportionallyDown
                } else if alone {
                    Self.imageScaling(values[ContentModeElementContract.contentMode] ?? .fit)
                } else {
                    .scaleProportionallyDown
                }
                let background = paintedColor(values[BackgroundElementContract.background]?.memberValue)
                // A destructive action's words in the system's red where the tree colors them not.
                let look = ButtonRoleLook(
                    values[ButtonContract.role], fills: background != nil,
                    colorsWords: values[TextColorElementContract.textColor] != nil)
                let textColor: NSColor = values[TextColorElementContract.textColor]
                    .flatMap { nsColor($0.memberValue) }
                    ?? (look.wordsInCritical ? .systemRed : view.kind == .link ? .linkColor : .controlTextColor)
                let stroke = values[BorderElementContract.stroke]?.memberValue
                let lineWidth = BoxArithmetic.outlineWidth(
                    stroke: stroke, width: values[BorderElementContract.lineWidth])
                let strokeColor = lineWidth > 0 ? AppKitBrush(stroke).lineColor : nil
                let breaking = NSLineBreakMode(values[LineBreakElementContract.lineBreak] ?? .wordWrap)

                view.apply(
                    text: caption,
                    image: shown.icon ? icon : nil,
                    imagePosition: position,
                    imageScaling: scaling,
                    font: Self.font(values),
                    textColor: textColor,
                    letterSpacing: values[LetterSpacingElementContract.letterSpacing] ?? 0,
                    backgroundColor: background,
                    strokeColor: strokeColor,
                    lineWidth: lineWidth,
                    shape: BoxArithmetic.outline(values[BorderElementContract.shape]?.memberValue),
                    lineBreakMode: breaking,
                    wraps: values[LineBreakElementContract.lineBreak]?.wraps == true,
                    enabled: values[EnabledElementContract.isEnabled] ?? true)
            }
            // AppKit's own key equivalent - the one stated, else the role's - pressing the button while its window is
            // in front, and the role's marks: the accent for the main action, AppKit's mark for a destructive one.
            button.applies(ShortcutElementContract.keyboardShortcut, ButtonContract.role) { control, values in
                let role = values[ButtonContract.role]
                let shortcut = KeyboardShortcuts.pressing(stated: values[ShortcutElementContract.keyboardShortcut], role: role)
                control.applyKeys(shortcut, role: role)
            }
            // Its form is read as it is made, and its address is the host layer's to open as it is chosen.
            button.property(ButtonContract.kind) { _, _ in }
            button.property(ButtonContract.address) { _, _ in }
            button.declares(ClickElementContract.clicked)
            button.declares(PressElementContract.pressed)
            button.declares(PressElementContract.released)
        })
    }

    /// Where an icon sits beside its caption.
    /// `image` standing in `room`: a picture that size, `image` placed in it as `aspect` says; a template stays one.
    static func fitted(_ image: NSImage, in room: Size, _ aspect: ContentMode) -> NSImage {
        let place = PictureArithmetic.place(
            Size(width: Double(image.size.width), height: Double(image.size.height)), in: room, aspect: aspect)
        let sized = NSImage(size: NSSize(width: room.width, height: room.height), flipped: false) { _ in
            image.draw(in: NSRect(x: place.x, y: place.y, width: place.width, height: place.height))
            return true
        }
        sized.isTemplate = image.isTemplate
        sized.accessibilityDescription = image.accessibilityDescription
        return sized
    }

    static func imagePosition(_ side: IconSide) -> NSControl.ImagePosition {
        switch side {
        case .top: .imageAbove
        case .end: .imageTrailing
        case .bottom: .imageBelow
        case .automatic, .start: .imageLeading
        }
    }

    /// How an icon standing alone fills the room it is given.
    ///
    /// `.fit` and `.fill` come out the same: a native button has no covering
    /// scale, which is what this host's declaration says about `contentMode`
    /// on a button.
    private static func imageScaling(_ aspect: ContentMode) -> NSImageScaling {
        switch aspect {
        case .stretch: .scaleAxesIndependently
        case .center: .scaleNone
        case .fit, .fill: .scaleProportionallyUpOrDown
        }
    }
}

#endif
