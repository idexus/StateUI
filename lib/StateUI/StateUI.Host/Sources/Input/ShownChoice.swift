// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// One choice as a host shows it, a picker's option and a tabbed view's tab alike: its words, its picture, and whether the
/// words show - out of sight they still name it to assistive technology.
/// Design: docs/design/host/pages.md#one-bar-of-tabs
@_spi(Host) public struct ShownChoice: Equatable, Sendable {
    /// Its words; empty for none.
    public let words: String

    /// The picture it shows; nil for none.
    public let picture: HostPicture?

    /// Whether its words show.
    public let showsWords: Bool

    /// The side of its words its picture is asked to stand on.
    private let side: IconSide

    /// The number of the value it stands for (`ChoiceElementContract.optionNumbers`): two values of one name are two choices as
    /// they change places, and a row made for a value finds it by this.
    public let number: Int

    /// The side its picture stands on: the one asked for, or `natural`, where the platform's control puts one.
    public func side(natural: IconSide = .start) -> IconSide { .standing(side, natural: natural) }

    /// The words it shows; empty while they are out of sight.
    public var shownWords: String { showsWords ? words : "" }

    /// The words it shows where its picture is `drawn`: all of them where the host found none to draw.
    public func words(beside drawn: Bool) -> String { drawn ? shownWords : words }

    /// A choice of `words` and `picture`, showing what `shows` asks for of the two (`TextAndIconArithmetic.shown`). A control
    /// that draws one of them alone (`oneOfTwo`) shows the words where both are asked for.
    public init(
        _ words: String, picture: HostPicture?, side: IconSide = .automatic, shows: TextAndIconShown? = nil,
        oneOfTwo: Bool = false, number: Int = 0
    ) {
        var shown = TextAndIconArithmetic.shown(shows, hasText: !words.isEmpty, hasPicture: picture != nil, onABar: false)
        if oneOfTwo, shown.text, shown.icon { shown.icon = false }
        (self.words, self.picture, showsWords, self.side) = (words, shown.icon ? picture : nil, shown.text, side)
        self.number = number
    }
}

extension MountedElement {
    /// A tabbed view's tabs as its bar shows them: each its page's title and picture.
    /// Design: docs/design/host/pages.md#one-bar-of-tabs
    public var shownTabs: [ShownChoice] {
        arrangedChildren.map {
            ShownChoice($0.value(PageElementContract.title.token)?.string ?? "", picture: HostPicture($0.value(.icon)))
        }
    }
}
