// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a toggle among views shows of its words and its picture, alike on every host: a switch or a box its words
/// alone or its control alone, a button its words and its picture as a button shows them.
/// Design: docs/design/host/pages.md#words-beside-a-picture
@_spi(Host) public struct ToggleFace<Picture> {
    /// What the toggle says it shows.
    public var said: TextAndIconShown?

    /// The form it is made as.
    public var form: ToggleForm

    /// Whether it has words.
    public var hasText: Bool

    /// Its picture, as the host resolved it.
    public var icon: Picture?

    /// A face made as `form` showing as `said` says, its words where `hasText`, `icon` resolved.
    public init(said: TextAndIconShown?, form: ToggleForm, hasText: Bool, icon: Picture? = nil) {
        self.said = said
        self.form = form
        self.hasText = hasText
        self.icon = icon
    }

    /// Whether its words show, and the picture standing beside or in place of them: nil where none stands.
    public var shown: (text: Bool, picture: Picture?) {
        let picture = form == .button ? icon : nil
        let shown = TextAndIconArithmetic.toggleShown(said, form: form, hasText: hasText, hasPicture: picture != nil)
        return (shown.text, shown.icon ? picture : nil)
    }
}
