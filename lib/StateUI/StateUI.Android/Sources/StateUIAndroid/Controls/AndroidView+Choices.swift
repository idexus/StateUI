// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

extension AndroidView {
    /// Writes `choices` on this view's `StateUIChoosing` - a picker's, a bar of tabs' - each its words, those of them that
    /// show, its picture and the side it stands on, `natural` where nothing asks for one; nil leaves them. The `title` shows
    /// while none is selected, and `selected`, nil for none, is written where `writesSelection`.
    /// Design: docs/design/host/pages.md#one-bar-of-tabs
    func write(
        _ choices: [ShownChoice]?, natural: IconSide, title: String = "", selected: Int?, writesSelection: Bool
    ) {
        Java.frame {
            let bitmaps = choices?.map { $0.picture.flatMap(AndroidPictures.bitmap) }
            let words = choices.flatMap { Java.strings($0.map(\.words)) }
            let shown = choices.flatMap { choices in
                Java.strings(zip(choices, bitmaps ?? []).map { $0.words(beside: $1 != nil) })
            }
            let pictures = bitmaps.flatMap { Java.array(of: JavaAPI.bitmap, $0.map { $0?.reference }) }
            let sides = choices.flatMap { Java.ints($0.map { AndroidButtonView.position(of: $0.side(natural: natural)) }) }
            withExtendedLifetime(bitmaps) {
                Java.call(
                    reference, JavaAPI.setOptions, .object(words), .object(shown), .object(pictures), .object(sides),
                    .object(Java.string(title)), .int(Int32(selected ?? -1)), .bool(writesSelection))
            }
        }
    }
}
