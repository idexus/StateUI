// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A button that stays pressed while it is on - a toggle's form on a toolbar: the page's own button, its state said to
/// assistive technology (`aria-pressed`), its words and the picture of its state in it, standing in a button's box; a
/// click turns it and says so.
/// Design: docs/design/platforms/web/controls.md#toggles
@MainActor
final class WebToggleButtonView: WebDOMView {
    /// The words it says, which name it.
    let caption = WebDOMView(tag: "span")

    var onToggled: (Bool) -> Void = { _ in }

    /// Whether it stands pressed.
    private(set) var isOn = false

    private var words = ""

    /// What it shows of its words and pictures, on and off.
    private var face = ToggleFace<HostPicture>(said: nil, form: .button, hasText: false)

    /// The picture of the state it stands in, before its words; nil where none shows.
    private var picture: WebImageView?

    /// The pictures found under none of their names, which stand nowhere.
    private var notFound: [HostPicture] = []

    /// The square its picture fills, in pixels - its own size for nil.
    private var pictureSize: Double?

    /// Where its picture stands of its words, the room between them and the square it fills.
    func setPlacement(side: IconSide, spacing: Double?, size: Double?) {
        WebButtonView.stand(in: self, side: side, spacing: spacing)
        guard size != pictureSize else { return }
        pictureSize = size
        showFace()
    }

    /// Its box - a fill, an outline and the shape both follow (`WebButtonBox`) - and the face it stands in: the
    /// page's own, filled with its tint while on, where the tree paints none; the tree's alone else, on and off.
    func setBox(fill: MemberValue?, stroke: MemberValue?, lineWidth: Double?, shape: MemberValue?) {
        let face = ButtonFace(background: fill, stroke: stroke)
        WebButtonBox.paint(
            self, fill: fill, stroke: stroke, lineWidth: lineWidth, shape: shape, clearsGround: !face.isPlatforms)
        attribute("data-boxed", face.wearsAccentWhileOn ? nil : "")
    }

    /// The layout its content stands in, in place of its words and picture; nil for a button made for its words.
    /// Design: docs/design/host/tree.md#a-controls-content
    let contentLayout: WebLayoutView?

    /// A toggle's button; `holdsContent` makes it for the views it stands in place of its words and picture.
    init(holdsContent: Bool = false) {
        contentLayout = holdsContent ? WebLayoutView(arrangement: .single) : nil
        super.init(tag: "button")
        attribute("type", "button")
        attribute("class", "stateui-button stateui-toggle-button")
        attribute("aria-pressed", "false")
        // A picture stands before the words as a button's does, 8 apart, till the tree says otherwise.
        WebButtonView.stand(in: self, side: .start, spacing: nil)
        WebRelay.insert(caption.node, into: node, at: 0)
        if let contentLayout {
            contentLayout.setIgnoresInput(true)
            WebRelay.insert(contentLayout.node, into: node, at: 0)
        }
        listen("click") { [weak self] in
            guard let self else { return }
            isOn.toggle()
            attribute("aria-pressed", isOn ? "true" : "false")
            showFace()
            onToggled(isOn)
        }
    }

    override var isControl: Bool { true }

    override func setEnabled(_ enabled: Bool) {
        attribute("disabled", enabled ? nil : "")
    }

    /// Its words where they show, naming it either way, and the picture of the state it stands in - alone where
    /// the words show not.
    private func showFace() {
        var face = self.face
        face.hasText = !words.isEmpty
        if let icon = face.icon, notFound.contains(icon) { face.icon = nil }
        if let off = face.offIcon, notFound.contains(off) { face.offIcon = nil }
        let shown = face.shown(isOn: isOn)
        // Holding content it shows that in place of its words and picture, which name it still.
        let wordsShown = shown.text && contentLayout == nil
        caption.attribute("hidden", wordsShown ? nil : "")
        attribute("aria-label", wordsShown || words.isEmpty ? nil : words)
        if let source = shown.picture, contentLayout == nil {
            let image = picture ?? WebImageView()
            if picture == nil { WebRelay.insert(image.node, into: node, at: 0) }
            picture = image
            image.onNotFound = { [weak self] in
                guard let self else { return }
                notFound.append(source)
                showFace()
            }
            image.apply(picture: source, aspect: .fit)
            WebButtonView.place(image, source: source, size: pictureSize)
        } else {
            picture?.release()
            picture = nil
        }
        attribute("data-alone", picture != nil && !shown.text ? "" : nil)
    }

    override func release() {
        picture?.release()
        caption.release()
        contentLayout?.release()
        super.release()
    }
}

extension WebToggleButtonView: WebToggling {
    var form: ToggleForm { .button }

    func setOn(_ on: Bool) {
        isOn = on
        attribute("aria-pressed", on ? "true" : "false")
        showFace()
    }

    func turnAsTheUser() {
        WebRelay.callMethod(node, "click")
    }

    /// Its words in their font, and the color they and its picture - a mask over the color around it - stand in.
    func setWords(_ words: String, look: TextLook) {
        self.words = words
        WebRelay.setText(caption.node, words)
        for (name, value) in WebCSS.font(look) where name != "color" { caption.style(name, value) }
        style("color", WebCSS.color(look.color))
        showFace()
    }

    func setFace(_ face: ToggleFace<HostPicture>) {
        self.face = face
        showFace()
    }

    func setTint(_ tint: MemberValue?) {
        style("--stateui-on", WebCSS.color(tint))
    }
}
