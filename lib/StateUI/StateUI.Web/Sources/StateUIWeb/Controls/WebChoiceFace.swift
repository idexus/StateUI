// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What a button or a label shows of a choice, a tabbed view's tab and a picker's option alike: its picture, then its words -
/// or the one of them that shows, words out of sight naming `named` all the same.
/// Design: docs/design/host/pages.md#one-bar-of-tabs
@MainActor
final class WebChoiceFace {
    /// What a screen reader reads the choice by: the button, a radio button's input.
    private let named: WebDOMView
    private let holder: WebDOMView
    private let words = WebDOMView(tag: "span")
    private var picture: WebImageView?

    /// The face of a choice on `holder`, standing after its first `first` children.
    init(on holder: WebDOMView, naming named: WebDOMView? = nil, after first: Int = 0) {
        (self.holder, self.named, at) = (holder, named ?? holder, first)
        WebRelay.insert(words.node, into: holder.node, at: first)
    }

    private let at: Int

    /// Shows `choice`, written only where it differs.
    func show(_ choice: ShownChoice) {
        WebRelay.setText(words.node, choice.words)
        words.setShown(choice.showsWords)
        named.attribute("aria-label", choice.showsWords ? nil : choice.words)
        named.attribute("title", choice.showsWords ? nil : choice.words)
        guard let shown = choice.picture else {
            picture?.release()
            return picture = nil
        }
        let image = picture ?? WebImageView()
        if picture == nil { WebRelay.insert(image.node, into: holder.node, at: at) }
        picture = image
        image.apply(picture: shown, aspect: .fit)
    }

    func release() {
        picture?.release()
        words.release()
    }
}
