// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One value of a picker as its label says it: its words, its picture and the side it stands on as they are now, whether a
/// state says them, and what is written on the label that no option shows, by name.
/// Design: docs/design/views/controls.md#a-pickers-options
struct PickerOptionWritten {
    let words: @MainActor () -> String
    let wordsFromState: Bool
    let icon: ImageSource?
    let side: @MainActor () -> IconSide
    let sideFromState: Bool
    let leftOut: [String]

    /// The option of the words `caption` alone.
    init(_ caption: String) {
        words = { caption }
        icon = nil
        side = { .automatic }
        (wordsFromState, sideFromState, leftOut) = (false, false, [])
    }

    /// The option saying `text`'s words with `icon` on `side` of them, `leftOut` what its label says that no option shows.
    @MainActor
    init(_ text: Text, icon: ImageSource?, side said: Given<IconSide>?, leftOut: [String]) {
        let key = TextElementContract.text.token
        if let state = text.node.driven[key], let current = state.current {
            words = { current().memberValue(as: state.laneKind)?.string ?? "" }
            wordsFromState = true
        } else {
            let written = text.node.properties[key]?.string ?? ""
            words = { written }
            wordsFromState = false
        }
        side = { said?.current ?? .automatic }
        sideFromState = if case .state? = said { true } else { false }
        (self.icon, self.leftOut) = (icon, leftOut)
    }
}
