// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Which of an element's words and picture show (`TextAndIconElement`), alike on every host: as it says - unsaid, or
/// `.automatic`, as its place shows them: a button among views both, a bar's item its picture alone - its words always
/// where it has no picture, its picture always where it has no words. Words out of sight still name it to assistive
/// technology.
/// Design: docs/design/host/pages.md#words-beside-a-picture
@_spi(Host) public enum TextAndIconArithmetic {
    /// Whether its words and its picture show: `said` what the element says, `hasText` whether it has words,
    /// `hasPicture` whether it has a picture, `onABar` whether it stands on a bar.
    public static func shown(
        _ said: TextAndIconShown?, hasText: Bool, hasPicture: Bool, onABar: Bool
    ) -> (text: Bool, icon: Bool) {
        guard hasPicture else { return (true, false) }
        guard hasText else { return (false, true) }
        switch said ?? .automatic {
        case .automatic: return (!onABar, true)
        case .textAndIcon: return (true, true)
        case .textOnly: return (true, false)
        case .iconOnly: return (false, true)
        }
    }

    /// Whether a toggle among views made as `form` shows its words and its picture: a switch's or a box's control
    /// stands where a picture would, so said its picture alone it stands alone, its words naming it out of sight, and
    /// its own picture is left out; a button shows them as a button does. `hasPicture` is a picture the host resolved.
    static func toggleShown(
        _ said: TextAndIconShown?, form: ToggleForm, hasText: Bool, hasPicture: Bool
    ) -> (text: Bool, icon: Bool) {
        guard form == .button else { return (shown(said, hasText: true, hasPicture: true, onABar: false).text, false) }
        return shown(said, hasText: hasText, hasPicture: hasPicture, onABar: false)
    }

    /// The picture a setting shows: its `off:` picture while it stands off, else its icon.
    /// Design: docs/design/host/pages.md#a-checked-entry
    static func settingPicture<Picture>(icon: Picture?, offIcon: Picture?, isOn: Bool) -> Picture? {
        isOn ? icon : offIcon ?? icon
    }
}

extension MountedElement {
    /// Which of this element's words and picture show where it stands: among views, or on a bar where `onABar`.
    public func textAndIconShown(onABar: Bool) -> (text: Bool, icon: Bool) {
        TextAndIconArithmetic.shown(
            value(.shows).flatMap(TextAndIconShown.init(memberValue:)), hasText: !(string(.text) ?? "").isEmpty,
            hasPicture: HostPicture(value(.icon)) != nil, onABar: onABar)
    }
}
