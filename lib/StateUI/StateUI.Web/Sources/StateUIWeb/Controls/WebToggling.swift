// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A toggle's control on the Web, whichever form it is made as - the checkbox as a switch or a box, or a button that
/// stays pressed: the turn it reports, and what the tree writes on it.
@MainActor
protocol WebToggling: WebDOMView {
    /// The layout its content stands in, in place of its words; nil for a toggle made for its words.
    var contentLayout: WebLayoutView? { get }

    /// The user turned it, to on or off.
    var onToggled: (Bool) -> Void { get set }

    /// Turns it as the program says: shown, and heard by nobody.
    func setOn(_ on: Bool)

    /// Turns it as the user's click does: it turns and reports the turn.
    func turnAsTheUser()

    /// The words it says, and their font and color; empty words, or words out of sight, show none.
    func setWords(_ words: String, look: TextLook)

    /// What it shows of its words - and, a button, of its pictures - on and off; words out of sight name it still.
    func setFace(_ face: ToggleFace<HostPicture>)

    /// The color it shows when on; nil for the page's accent.
    func setTint(_ tint: MemberValue?)

    /// The form it is made as.
    var form: ToggleForm { get }
}

extension WebToggleView: WebToggling {}
