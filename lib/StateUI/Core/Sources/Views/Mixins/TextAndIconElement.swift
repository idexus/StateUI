// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a button, a toggle and a bar's item share: which of their words and picture show.
///
///     Button {
///         delete()
///     } label: {
///         Label("Delete", icon: "trash.png")
///     }
///     .shows(.iconOnly)
///     Toggle("Wi-Fi", isOn: $wifi)
///         .shows(.iconOnly)
public protocol TextAndIconElement: PropertyContainer {}

extension TextAndIconElement {
    /// Which of its words and picture show. `.automatic`, as unsaid, shows a button's words beside its picture and a
    /// bar's item's picture alone. Words out of sight still name it to assistive technology - a bar's item's stand
    /// in its tip too; one with no picture always shows its words. A toggle standing as a button shows the two as a
    /// button does; a switch or a check box shows no picture, its control standing where one would, so `.iconOnly`
    /// leaves the control alone.
    public func shows(_ value: TextAndIconShown) -> Modified {
        guard value == .automatic else { return setValue(TextAndIconElementContract.shows, value) }
        // `.automatic` is what an element says by saying nothing: a state given before it, given up.
        guard WornMembers.takes(node.writtenContract, TextAndIconElementContract.shows) else { return modified { _ in } }
        return modified {
            $0.givesUp(TextAndIconElementContract.shows.token)
            $0.properties[TextAndIconElementContract.shows.token] = nil
        }
    }
}

extension TextAndIconElement where Self: VisualElement {
    /// `shows` from a state, `$x`: the host sets each new value as it stands, and no view is rebuilt for it.
    public func shows(_ state: Binding<TextAndIconShown>) -> Modified {
        twin(TextAndIconElementContract.shows, by: state)
    }
}
