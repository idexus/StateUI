// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIApple

/// The words and the link offered in UIKit's activity sheet, presented over what the window shows - from its
/// middle on an iPad - and answered once: whether the user completed an activity with them.
/// Design: docs/design/platforms/uikit/runtime.md#sharing
@MainActor
final class UIKitShareSheet {
    /// What is offered, as the host layer reads it.
    let shared: HostShare

    /// The sheet, once it is presented.
    private(set) var controller: UIActivityViewController?

    private var answer: ((Result<ShareResult, ActFailure>) -> Void)?

    /// The window's root it passes over, told once the sheet has its answer.
    private weak var root: UIKitRootViewController?

    init(_ shared: HostShare) {
        self.shared = shared
    }

    /// Presents the sheet through the window's `root`; `answer` hears once whether the user shared.
    func offer(in root: UIKitRootViewController, answer: @escaping (Result<ShareResult, ActFailure>) -> Void) {
        self.answer = answer
        let controller = UIActivityViewController(activityItems: shared.items, applicationActivities: nil)
        controller.completionWithItemsHandler = { [weak self] _, completed, _, error in
            MainActor.assumeIsolated {
                self?.finish(error.map(HostShare.failure) ?? .success(completed ? .completed : .cancelled))
            }
        }
        self.controller = controller
        self.root = root
        root.pass(controller)
    }

    /// A test's answer for the user: shared, or cancelled - the sheet taken away.
    func answerForTesting(shared: Bool) {
        controller?.dismiss(animated: false)
        finish(.success(shared ? .completed : .cancelled))
    }

    /// Tells whether the user shared, once, and lets the root present what waits after the sheet.
    private func finish(_ result: Result<ShareResult, ActFailure>) {
        guard let answer else { return }
        self.answer = nil
        answer(result)
        if let controller { root?.passed(controller) }
    }
}
#endif
