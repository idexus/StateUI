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

    /// The two of them, in a line or one under the other.
    private let box = WebDOMView(tag: "span")
    private let words = WebDOMView(tag: "span")
    private var picture: WebImageView?

    /// The face of a choice on `holder`, standing after its first `first` children.
    init(on holder: WebDOMView, naming named: WebDOMView? = nil, after first: Int = 0) {
        self.named = named ?? holder
        box.attribute("class", "stateui-choice")
        WebRelay.insert(words.node, into: box.node, at: 0)
        WebRelay.insert(box.node, into: holder.node, at: first)
    }

    /// The picture found under none of its names; nil for none.
    private var notFound: HostPicture?

    /// Shows `choice`: its words where no picture is found for it, as every host does.
    func show(_ choice: ShownChoice) {
        let shown = choice.picture == notFound ? nil : choice.picture
        let wordsShow = shown == nil || choice.showsWords
        WebRelay.setText(words.node, choice.words)
        words.setShown(wordsShow)
        WebButtonView.stand(in: box, side: choice.side(), spacing: choice.side().isBeside ? 6 : 2)
        named.attribute("aria-label", wordsShow ? nil : choice.words)
        named.attribute("title", wordsShow ? nil : choice.words)
        guard let shown else {
            picture?.release()
            return picture = nil
        }
        let image = picture ?? WebImageView()
        if picture == nil { WebRelay.insert(image.node, into: box.node, at: 0) }
        picture = image
        image.onNotFound = { [weak self] in
            self?.notFound = shown
            self?.show(choice)
        }
        image.apply(picture: shown, aspect: .fit)
    }

    func release() {
        picture?.release()
        words.release()
        box.release()
    }
}
