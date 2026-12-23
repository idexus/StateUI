// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension WinUIStrings {
    /// `choices` - a tabbed view's tabs, a picker's options - as the relay takes them: each one's words, whether they show,
    /// and its picture's names.
    /// Design: docs/design/host/pages.md#one-bar-of-tabs
    @MainActor
    static func withChoices(
        _ choices: [ShownChoice],
        _ body: (UnsafePointer<UnsafePointer<CChar>?>, UnsafePointer<Bool>, UnsafePointer<UnsafePointer<CChar>?>, Int32) -> Void
    ) {
        withCStrings(choices.map(\.words)) { words in
            withCStrings(choices.map { lines(WinUIPictures.lines($0.picture)) }) { icons in
                choices.map(\.showsWords).withUnsafeBufferPointer { shows in
                    // An empty list still hands the relay an address.
                    var none = false
                    withUnsafePointer(to: &none) { body(words, shows.baseAddress ?? $0, icons, Int32(choices.count)) }
                }
            }
        }
    }
}
