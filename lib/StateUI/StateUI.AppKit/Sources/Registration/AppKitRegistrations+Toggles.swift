// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension AppKitRegistrations {
    /// A toggle, a switch or a check box: one value the user turns on, taken whole with the enabled state and the words
    /// each says beside it, in their case and color.
    static func toggles(_ registry: Registry<NSView>) {
        // Each form is another control: the toggle is made as the one it is made with, the Mac's own where unsaid.
        registry.add(ToggleContract.self, create: { reports -> NSView in
            let holdsContent = ControlContent.shows(made: reports.made)
            let toggle: any AppKitToggling = switch ToggleForm(made: reports.made, platform: AppKitRealization.platformToggle) {
            case .switch: AppKitSwitchView(holdsContent: holdsContent)
            case .checkbox: AppKitCheckBoxView(holdsContent: holdsContent)
            case .button: AppKitToggleButtonView(holdsContent: holdsContent)
            }
            toggle.onToggled = { on in
                reports.report(ToggleElementContract.isOn, on, as: ToggleElementContract.toggled)
            }
            return toggle
        }, members: { (toggle: Registration<ToggleContract, NSView>) in
            toggle.property(IconPlacementElementContract.iconSpacing) { view, spacing in
                ((view as? AppKitToggleButtonView)?.cell as? AppKitButtonCell)?.iconSpacing = spacing
            }
            toggle.applies(
                ToggleElementContract.isOn, EnabledElementContract.isEnabled, TintElementContract.tint,
                TextAndIconElementContract.shows, IconElementContract.icon,
                IconPlacementElementContract.iconSize, TextMembers.captionMembers + TextMembers.captionFontMembers
            ) { view, values in
                let control = view as! any AppKitToggling
                // Only a button shows a picture, in the square its size says: a switch's or a box's is never resolved.
                let resolve = { (source: ImageSource?) -> NSImage? in
                    guard control.form == .button else { return nil }
                    let image = HostPicture(source, dark: false)
                        .flatMap { (view as? any AppKitPictureResolving)?.picture?($0) }
                    return image.map { image in
                        PictureArithmetic.iconRoom(values[IconPlacementElementContract.iconSize])
                            .map { AppKitRegistrations.fitted(image, in: $0, .fit) } ?? image
                    }
                }
                let text = TextMembers.caption(values)
                let look = TextMembers.captionLook(values)
                control.apply(
                    on: values[ToggleElementContract.isOn] ?? false,
                    enabled: values[EnabledElementContract.isEnabled] ?? true,
                    tint: values[TintElementContract.tint].flatMap { nsColor($0.memberValue) },
                    text: text,
                    textColor: values[TextColorElementContract.textColor].flatMap { nsColor($0.memberValue) },
                    font: look.saysFont ? appKitFont(look, fallback: NSFont.systemFont(ofSize: NSFont.systemFontSize)) : nil,
                    face: ToggleFace(
                        said: values[TextAndIconElementContract.shows], form: control.form, hasText: !text.isEmpty,
                        icon: resolve(values[IconElementContract.icon])))
            }
            // A toggle's button paints its own box and stands its picture as a button does; under a switch and a box
            // a layer paints the fill, as under any view.
            toggle.applies(
                BackgroundElementContract.background, BorderElementContract.shape, BorderElementContract.stroke,
                BorderElementContract.lineWidth, IconPlacementElementContract.iconSide) { view, values in
                let background = values[BackgroundElementContract.background]?.memberValue
                guard let button = view as? AppKitToggleButtonView else {
                    view.wantsLayer = true
                    view.layer?.backgroundColor = paintedColor(background)?.cgColor
                    return
                }
                let stroke = values[BorderElementContract.stroke]?.memberValue
                let lineWidth = BoxArithmetic.outlineWidth(stroke: stroke, width: values[BorderElementContract.lineWidth])
                button.setBox(
                    fill: paintedColor(background),
                    outline: (lineWidth > 0 ? AppKitBrush(stroke).lineColor : nil).map { ($0, CGFloat(lineWidth)) },
                    shape: BoxArithmetic.outline(values[BorderElementContract.shape]?.memberValue),
                    face: ButtonFace(background: background, stroke: stroke),
                    side: AppKitRegistrations.imagePosition(.standing(values[IconPlacementElementContract.iconSide])))
            }
            toggle.declares(ToggleElementContract.toggled)
        })
    }
}

#endif
