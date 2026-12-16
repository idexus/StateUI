// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// WinUI's part of the files the user opens and saves and of what Windows launches (`HostActs.files`): Windows' own
/// file dialogs over the window the user is in, a file read and written beside the UI thread, `Launcher`. Each answer
/// comes back by its ticket.
/// Design: docs/design/platforms/winui/runtime.md#files
@MainActor
final class WinUIFileToolkit: FileToolkit {
    private unowned let runtime: WinUIRuntime

    /// What hears each dialog's files, each file's bytes and each launch's answer, by the ticket the relay hands back.
    private let dialogs = NumberedTable<(Result<[ChosenFile], ActFailure>) -> Void>()
    private let reads = NumberedTable<(Result<[UInt8], ActFailure>) -> Void>()
    private let launches = NumberedTable<(Bool) -> Void>()

    /// Whether a launch is only held, never handed to Windows: a test's, which answers it as taken.
    var holdsLaunchesForTesting = false

    /// What the host handed Windows to launch, in order - an address as written, a file by its path - while a test
    /// holds the launches.
    private(set) var launchedForTesting: [String] = []

    init(runtime: WinUIRuntime) {
        self.runtime = runtime
    }

    func show(
        _ dialog: HostFileDialog, over window: MountedElement?,
        answered: @escaping (Result<[ChosenFile], ActFailure>) -> Void
    ) -> MountedElement? {
        guard let window = runtime.window(asked: window), let element = runtime.element(of: window) else { return nil }
        let ticket = dialogs.hold(answered)
        let kind: StateUIFileDialogKind = switch dialog.kind {
        case .open: .open
        case .openSeveral: .openSeveral
        case .save: .save
        }
        let captions = dialog.types.map(\.caption)
        let counts = dialog.types.map { Int32($0.extensions.count) }
        // The captions, then every kind's extensions in turn, then the name a save suggests.
        WinUIStrings.withCStrings(captions + dialog.types.flatMap(\.extensions) + [dialog.name]) { strings in
            let named = Array(strings.prefix(captions.count))
            let extensions = Array(strings.dropFirst(captions.count).dropLast())
            named.withUnsafeBufferPointer { named in
                extensions.withUnsafeBufferPointer { extensions in
                    counts.withUnsafeBufferPointer { counts in
                        dialog.contents.withUnsafeBufferPointer { contents in
                            var relayed = StateUIFileDialog(
                                kind: kind, typeCount: Int32(captions.count), captions: named.baseAddress,
                                extensionCounts: counts.baseAddress, extensions: extensions.baseAddress,
                                name: strings.last ?? nil, contents: contents.baseAddress,
                                length: Int64(contents.count))
                            stateui_winui_show_file_dialog(window.handle, ticket, &relayed)
                        }
                    }
                }
            }
        }
        return element
    }

    /// The dialog under `ticket` closed: the files chosen, by their paths and names, or why it failed.
    func chose(ticket: Int64, files: [ChosenFile], failure: String?) {
        dialogs.take(ticket)?(failure.map { .failure(ActFailure($0)) } ?? .success(files))
    }

    func replace(_ file: ChosenFile, contents: [UInt8], answered: @escaping (DocumentWriteError?) -> Void) {
        let ticket = reads.hold { answered(Self.replacementResult($0)) }
        contents.withUnsafeBufferPointer {
            stateui_winui_replace_file(ticket, file.address, $0.baseAddress, Int64($0.count))
        }
    }

    func read(_ file: ChosenFile, atMost maximum: Int?, answered: @escaping (Result<[UInt8], ActFailure>) -> Void) {
        let ticket = reads.hold(answered)
        stateui_winui_read_file(ticket, file.address, Int64(maximum ?? -1))
    }

    /// The file read under `ticket`: its bytes, or why they could not be read.
    func read(ticket: Int64, bytes: [UInt8], failure: String?) {
        reads.take(ticket)?(failure.map { .failure(ActFailure($0)) } ?? .success(bytes))
    }

    func launch(_ file: ChosenFile, answered: @escaping (Bool) -> Void) {
        guard !holdLaunch(file.address, answered) else { return }
        stateui_winui_launch(launches.hold(answered), file.address, true)
    }

    func launch(address: String, answered: @escaping (Bool) -> Void) {
        guard !holdLaunch(address, answered) else { return }
        stateui_winui_launch(launches.hold(answered), address, false)
    }

    /// Keeps `target` where a test holds the launches, answered as taken - never in the turn that asked; whether it
    /// did.
    private func holdLaunch(_ target: String, _ answered: @escaping (Bool) -> Void) -> Bool {
        guard holdsLaunchesForTesting else { return false }
        launchedForTesting.append(target)
        Task { @MainActor in answered(true) }
        return true
    }

    /// What was launched under `ticket` was taken by an application, or not.
    func launched(ticket: Int64, taken: Bool) {
        launches.take(ticket)?(taken)
    }
}
