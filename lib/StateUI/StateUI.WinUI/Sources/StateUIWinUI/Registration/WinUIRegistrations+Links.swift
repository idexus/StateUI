// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension WinUIRegistrations {
    /// A link: its words in their case and their color, and whether it can be chosen; a click the host layer opens
    /// its address on.
    static func links(_ registry: Registry<WinUIView>) {
        registry.add(LinkContract.self, create: { reports in
            let link = WinUILinkView(holdsContent: ControlContent.shows(made: reports.made))
            link.onClicked = { reports.raise(ClickElementContract.clicked) }
            return link
        }, members: { link in
            link.applies(TextMembers.captionMembers) { view, values in
                view.setText(TextMembers.caption(values))
                // A link showing content shows none of its words: WinUI would hand their color down to the content.
                view.setForeground(view.contentLayout == nil ? values[TextColorElementContract.textColor]?.memberValue : nil)
            }
            link.property(EnabledElementContract.isEnabled) { view, enabled in
                view.setEnabled(enabled ?? true)
            }
            // The address is the host layer's to open as the link is chosen; the view holds nothing of it.
            link.property(LinkContract.address) { _, _ in }
            link.declares(ClickElementContract.clicked)
        })
    }
}
