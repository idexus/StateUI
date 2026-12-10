// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A toggle as a button that stays pressed while it is on - its form on a toolbar: a WinUI `ToggleButton`, its words
/// its content, the picture of its state beside them or in their place as a button stands one, in a button's box.
@MainActor
final class WinUIToggleButtonView: WinUIToggleView {
    init(holdsContent: Bool = false) {
        super.init(form: .button, holdsContent: holdsContent) { number in stateui_winui_toggle_button_make(number) }
    }

    /// Its content, the picture with the words, as a button's; its words alone where it shows none, as written.
    override func show(picture: HostPicture?, words: String) {
        shown = (picture, words)
        guard let picture else { return }
        stateui_winui_button_set_content(
            handle, words, WinUIStrings.lines(WinUIPictures.lines(picture)), placement.side.rawValue,
            placement.spacing ?? -1, ContentMode.fit.rawValue, PictureArithmetic.iconRoom(placement.size)?.width ?? -1,
            false, false)
    }

    /// The picture it shows now beside its words, and where it stands of them, the room between them and the square
    /// it fills, in DIPs - WinUI's gap and the picture's own size for nil.
    private var shown: (picture: HostPicture?, words: String) = (nil, "")
    private var placement: (side: IconSide, spacing: Double?, size: Double?) = (.start, nil, nil)

    /// Where its picture stands, the room beside it and the square it fills.
    func setPlacement(side: IconSide, spacing: Double?, size: Double?) {
        guard placement != (side, spacing, size) else { return }
        placement = (side, spacing, size)
        if shown.picture != nil { show(picture: shown.picture, words: shown.words) }
    }

    /// Its tint while on, and the face it stands in: WinUI's own, filled with the tint while on, where the tree paints
    /// none; the tree's alone else, on and off - each the one writer of the keys it reads while on.
    private var tint: MemberValue?
    private var buttonFace = ButtonFace(background: nil, stroke: nil)

    override func setTint(_ tint: MemberValue?) {
        self.tint = tint
        if buttonFace.wearsAccentWhileOn { super.setTint(tint) }
    }

    /// Its box - a fill, an outline and the shape both follow - and the face it stands in.
    func setBox(fill: MemberValue?, background: MemberValue?, stroke: MemberValue?, lineWidth: Double?, shape: MemberValue?) {
        let face = ButtonFace(background: background, stroke: stroke)
        let accentReturns = face.wearsAccentWhileOn && !buttonFace.wearsAccentWhileOn
        buttonFace = face
        WinUIButtonBox.paint(
            self, background: fill, stroke: stroke, lineWidth: lineWidth, shape: shape, whileOnToo: !face.isPlatforms)
        if accentReturns { super.setTint(tint) }
    }
}
