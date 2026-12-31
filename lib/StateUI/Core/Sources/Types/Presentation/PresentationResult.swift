// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// How the movements a presentation change started ended: what `PresentationChange.settled()` answers.
public enum PresentationResult: Equatable, Sendable {
    /// Every movement came to rest where the change sent it - or the change started none.
    case settled

    /// At least one movement ended otherwise: a later write sent what it moved elsewhere, it was stopped, its view
    /// left first, or a view's exit was not drawn to its end.
    case interrupted

    /// Nothing shows the handle's view: the writes stand, and nothing of them was drawn.
    case notPresented
}
