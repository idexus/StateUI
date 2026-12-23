// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension UIKitRegistrations {
    /// A toggle, a switch or a check box: whether it is on, whether it can be turned, and the turn the user makes; its color,
    /// and the words it says beside it.
    static func toggles(_ registry: Registry<UIView>) {
        // Each form is another control: the toggle is made as the one it is made with, iOS's own where unsaid.
        registry.add(ToggleContract.self, create: { reports -> UIView in
            let holdsContent = ControlContent.shows(made: reports.made)
            let toggle: any UIKitToggling = switch ToggleForm(made: reports.made, platform: UIKitRealization.platformToggle) {
            case .switch: UIKitSwitchView(holdsContent: holdsContent)
            case .checkbox: UIKitCheckBoxView(holdsContent: holdsContent)
            case .button: UIKitToggleButtonView(holdsContent: holdsContent)
            }
            toggle.onToggled = { on in reports.report(ToggleElementContract.isOn, on, as: ToggleElementContract.toggled) }
            return toggle
        }, members: { (toggle: Registration<ToggleContract, UIView>) in
            toggle.property(ToggleElementContract.isOn) { view, on in (view as! any UIKitToggling).setOn(on ?? false) }
            toggle.property(EnabledElementContract.isEnabled) { view, enabled in
                (view as! any UIKitToggling).setEnabled(enabled ?? true)
            }
            toggle.property(TintElementContract.tint) { view, tint in
                (view as! any UIKitToggling).setTint(tint.flatMap { UIColor(stateUI: $0.memberValue) })
            }
            toggle.applies(TextMembers.captionMembers + TextMembers.captionFontMembers) { view, values in
                (view as! any UIKitToggling).setWords(TextMembers.caption(values), look: TextMembers.captionLook(values))
            }
            toggle.applies(
                TextAndIconElementContract.shows, IconElementContract.icon, ToggleElementContract.offIcon,
                IconPlacementElementContract.iconSize, IconPlacementElementContract.iconSide,
                IconPlacementElementContract.iconSpacing) { view, values in
                let control = view as! any UIKitToggling
                // Only a button shows a picture, in the square its size says: a switch's or a box's is never resolved.
                let resolve = { (source: ImageSource?) -> UIImage? in
                    guard control.form == .button else { return nil }
                    return HostPicture(source, dark: false).flatMap(UIKitRuntime.image).map { image in
                        PictureArithmetic.iconRoom(values[IconPlacementElementContract.iconSize])
                            .map { Self.fitted(image, in: $0, .fit) } ?? image
                    }
                }
                control.setFace(ToggleFace(
                    said: values[TextAndIconElementContract.shows], form: control.form, hasText: true,
                    icon: resolve(values[IconElementContract.icon]), offIcon: resolve(values[ToggleElementContract.offIcon])))
                (view as? UIKitToggleButtonView)?.setPlacement(
                    side: .standing(values[IconPlacementElementContract.iconSide]),
                    spacing: values[IconPlacementElementContract.iconSpacing])
            }
            toggle.property(PaddingElementContract.padding) { view, padding in
                (view as? UIKitToggleButtonView)?.setPadding(padding)
            }
            // A toggle's button paints its own box as a button does; behind a switch and a box the view's color
            // stands, as behind any view.
            toggle.applies(
                BackgroundElementContract.background, BorderElementContract.shape, BorderElementContract.stroke,
                BorderElementContract.lineWidth) { view, values in
                let background = values[BackgroundElementContract.background]?.memberValue
                let painted = HostMaterial(background).painted
                guard let button = view as? UIKitToggleButtonView else {
                    view.backgroundColor = painted.flatMap(UIColor.init(stateUI:))
                    return
                }
                let stroke = values[BorderElementContract.stroke]?.memberValue
                button.setBox(
                    fill: painted, stroke: stroke, width: values[BorderElementContract.lineWidth],
                    shape: values[BorderElementContract.shape]?.memberValue,
                    face: ButtonFace(background: background, stroke: stroke))
            }
            toggle.declares(ToggleElementContract.toggled)
        })
    }
}
#endif
