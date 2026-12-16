// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import QuickLook
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIApple
@_spi(Host) import StateUIHost

/// UIKit's part of the files the user opens and saves and of what iOS launches (`HostActs.files`): UIKit's document
/// picker over what the user's window shows, a file read beside the UI thread, a file previewed, an address opened.
/// Design: docs/design/platforms/uikit/runtime.md#files
@MainActor
final class UIKitFileToolkit: FileToolkit {
    private unowned let runtime: UIKitRuntime

    /// The dialog showing now, where one is.
    private(set) var showing: UIKitFileDialog?

    /// Whether a launch is only recorded, never handed to iOS: a test's.
    var holdsLaunchesForTesting = false

    /// What the host held of a test's launches, in order: an address as written, a file by its path.
    private(set) var launchedForTesting: [String] = []

    init(runtime: UIKitRuntime) {
        self.runtime = runtime
    }

    func show(
        _ dialog: HostFileDialog, over window: MountedElement?,
        answered: @escaping (Result<[ChosenFile], ActFailure>) -> Void
    ) -> MountedElement? {
        guard let root = runtime.root(asked: window), let window = root.view.window.flatMap(runtime.element(of:))
        else { return nil }
        let asked = UIKitFileDialog(dialog)
        showing = asked
        asked.ask(in: root) { [weak self] chosen in
            self?.showing = nil
            answered(chosen)
        }
        return window
    }

    func replace(_ file: ChosenFile, contents: [UInt8], answered: @escaping (DocumentWriteError?) -> Void) {
        Task { @MainActor in answered(await DocumentWrite.replace(file, with: contents)) }
    }

    func read(_ file: ChosenFile, atMost maximum: Int?, answered: @escaping (Result<[UInt8], ActFailure>) -> Void) {
        let path = file.address
        Task { @MainActor in answered(await Self.bytes(at: path, atMost: maximum)) }
    }

    /// The file's bytes, or its first `maximum` of them, read no further.
    @concurrent private static func bytes(at path: String, atMost maximum: Int?) async -> Result<[UInt8], ActFailure> {
        do {
            let url = URL(fileURLWithPath: path)
            guard let maximum else { return .success(Array(try Data(contentsOf: url))) }
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            return .success(Array(try handle.read(upToCount: maximum) ?? Data()))
        } catch {
            return .failure(ActFailure(error.localizedDescription))
        }
    }

    /// Shows the file in iOS's preview over what the user's window shows; whether it can be previewed.
    func launch(_ file: ChosenFile, answered: @escaping (Bool) -> Void) {
        let url = URL(fileURLWithPath: file.address)
        let holds = holdsLaunchesForTesting
        if holds { launchedForTesting.append(file.address) }
        Task { @MainActor [weak self] in
            if holds { return answered(true) }
            guard QLPreviewController.canPreview(url as NSURL), let root = self?.runtime.userRoot else {
                return answered(false)
            }
            root.pass(UIKitFilePreview(url, in: root))
            answered(true)
        }
    }

    func launch(address: String, answered: @escaping (Bool) -> Void) {
        let url = URL(string: address).flatMap { $0.scheme == nil ? nil : $0 }
        let holds = holdsLaunchesForTesting
        if holds, url != nil { launchedForTesting.append(address) }
        Task { @MainActor in
            guard let url else { return answered(false) }
            answered(holds ? true : await UIApplication.shared.open(url))
        }
    }
}

/// iOS's preview of one file, its own data source.
private final class UIKitFilePreview: QLPreviewController, QLPreviewControllerDataSource {
    private let file: URL
    private weak var root: UIKitRootViewController?

    /// A preview of `file`, which tells the window's `root` once the user closed it.
    init(_ file: URL, in root: UIKitRootViewController) {
        self.file = file
        self.root = root
        super.init(nibName: nil, bundle: nil)
        dataSource = self
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed { root?.passed(self) }
    }

    required init?(coder: NSCoder) {
        fatalError("UIKitFilePreview is made in code")
    }

    func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
        1
    }

    func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> any QLPreviewItem {
        file as NSURL
    }
}
#endif
