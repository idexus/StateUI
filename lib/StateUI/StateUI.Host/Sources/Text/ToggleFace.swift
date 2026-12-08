// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a toggle among views shows of its words and its pictures, on and off, alike on every host: a switch or a box
/// its words alone or its control alone, a button its words and the picture of the state it stands in as a button
/// shows them. A host keeps it and asks again as the user turns the toggle.
/// Design: docs/design/host/pages.md#words-beside-a-picture
@_spi(Host) public struct ToggleFace<Picture> {
    /// What the toggle says it shows.
    public var said: TextAndIconShown?

    /// The form it is made as.
    public var form: ToggleForm

    /// Whether it has words.
    public var hasText: Bool

    /// The picture it shows on - and off where it has no other - as the host resolved it.
    public var icon: Picture?

    /// The picture it shows off, as the host resolved it.
    public var offIcon: Picture?

    /// A face made as `form` showing as `said` says, its words where `hasText`, `icon` and `offIcon` resolved.
    public init(said: TextAndIconShown?, form: ToggleForm, hasText: Bool, icon: Picture? = nil, offIcon: Picture? = nil) {
        self.said = said
        self.form = form
        self.hasText = hasText
        self.icon = icon
        self.offIcon = offIcon
    }

    /// Whether its words show standing `isOn`, and the picture standing beside or in place of them: nil where none
    /// stands.
    public func shown(isOn: Bool) -> (text: Bool, picture: Picture?) {
        let picture = form == .button ? TextAndIconArithmetic.settingPicture(icon: icon, offIcon: offIcon, isOn: isOn) : nil
        let shown = TextAndIconArithmetic.toggleShown(said, form: form, hasText: hasText, hasPicture: picture != nil)
        return (shown.text, shown.icon ? picture : nil)
    }
}
