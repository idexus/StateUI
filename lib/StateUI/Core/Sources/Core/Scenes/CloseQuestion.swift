// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One asking of one answer of a window's page whether the window may close: what the handler answers lands
/// here, by the task the asking started it in.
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

    /// What the handler answered; nil while it has not - and for good where it threw or its run was superseded.
    private(set) var answer: Bool?

    /// Whether the asking is over: a task the handler started still reads the question, and no longer answers it.
    private(set) var isOver = false

    init(scene: OpenScene, window: String) {
        self.scene = scene
        self.window = window
        asker = Self.current
    }

    /// The handler answered; a superseded run's answer is none - its page left, or is no longer asked.
    func heard(_ agreed: Bool) {
        guard !isOver, HandlerRun.current?.superseded != true else { return }
        answer = agreed
    }

    /// The handler's run ended: the question is over, whatever task it started lives on.
    func end() {
        isOver = true
    }

    /// Whether the calling task answers now, itself or through the question it was asked in, for one of `windows`
    /// of `scene`: a close of it asked from there would wait for its own answer. A question that is over holds
    /// nobody: a task its answer started closes the window later as anyone does.
    static func answers(for windows: [String], of scene: OpenScene) -> Bool {
        var question = current
        while let each = question {
            if !each.isOver, each.scene === scene, windows.contains(each.window) { return true }
            question = each.asker
        }
        return false
    }
}
