// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One asking of one element of a window whether the window may close: what its handlers answer lands here, by
/// the task the asking started each in.
/// Design: docs/design/core/scenes.md#a-close-that-is-asked
@MainActor
final class CloseQuestion {
    /// The question the calling task answers; nil outside every asking.
    @TaskLocal static var current: CloseQuestion?

    /// The scene and the window asked about.
    let scene: OpenScene
    let window: String

    /// The question in whose answer this one was asked, where a page asked to close closes another window.
    let asker: CloseQuestion?

    /// How many handlers answered, and whether one refused.
    private(set) var answers = 0
    private(set) var refused = false

    init(scene: OpenScene, window: String) {
        self.scene = scene
        self.window = window
        asker = Self.current
    }

    /// One handler answered; a superseded run's answer is none - its page left, or is no longer asked.
    func heard(_ agreed: Bool) {
        guard HandlerRun.current?.superseded != true else { return }
        answers += 1
        if !agreed { refused = true }
    }

    /// Whether the calling task answers, itself or through the question it was asked in, for one of `windows` of
    /// `scene`: a close of it asked from there would wait for its own answer.
    static func answers(for windows: [String], of scene: OpenScene) -> Bool {
        var question = current
        while let each = question {
            if each.scene === scene, windows.contains(each.window) { return true }
            question = each.asker
        }
        return false
    }
}
