// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A control standing an author's content over itself, in the room it keeps for its words - a button, a toggle.
/// Design: docs/design/platforms/android/controls.md#a-controls-content
@MainActor
protocol AndroidContentFace: AndroidTextualView {
    /// The holder its content stands in; nil for a control made for its words.
    var contentHolder: AndroidControlContent? { get }

    /// The room between its edges and its content, in points: where it draws its words.
    var contentRoom: (left: Double, top: Double, right: Double, bottom: Double) { get }
}
