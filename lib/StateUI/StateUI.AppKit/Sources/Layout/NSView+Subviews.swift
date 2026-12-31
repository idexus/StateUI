// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

@MainActor
extension NSView {
    /// Makes `wanted` the view's children, in order, over the material or glass its box draws, which stays. A child
    /// that stays is moved, never removed, so it keeps the keyboard.
    func replaceSubviews(with wanted: [NSView]) {
        let surfaces = subviews.filter { $0 is any AppKitBackdrop }
        let children = subviews.filter { !($0 is any AppKitBackdrop) }
        let alreadyArranged = children.count == wanted.count
            && zip(children, wanted).allSatisfy { $0 === $1 }
        guard !alreadyArranged else { return }

        for child in wanted {
            child.translatesAutoresizingMaskIntoConstraints = true
        }
        subviews = surfaces + wanted
    }
}
#endif
