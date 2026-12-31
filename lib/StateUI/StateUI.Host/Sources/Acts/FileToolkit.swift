// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a host's toolkit does for the files the user opens and saves and for what the system launches
/// (`HostActs.files`), handed to its `HostActPerformer` beside its `ActToolkit`.
/// Design: docs/design/host/runtime.md#files
@_spi(Host) @MainActor public protocol FileToolkit: AnyObject {
    /// Shows `dialog` over `window` - the window the user is in where nil - and calls `answered` with the files
    /// chosen - none where they cancelled, a save's once its contents stand written - or why it failed: the window
    /// element it shows it over, which takes it away when it goes; nil where there is no window to show it over.
    func show(
        _ dialog: HostFileDialog, over window: MountedElement?,
        answered: @escaping (Result<[ChosenFile], ActFailure>) -> Void
    ) -> MountedElement?

    /// Replaces the document's contents. A nil error confirms success.
    func replace(_ file: ChosenFile, contents: [UInt8], answered: @escaping (DocumentWriteError?) -> Void)

    /// Reads `file` - whole for a nil `maximum`, else its first `maximum` bytes at most, never the rest of a longer
    /// one - and calls `answered` with its bytes or why they could not be read.
    func read(_ file: ChosenFile, atMost maximum: Int?, answered: @escaping (Result<[UInt8], ActFailure>) -> Void)

    /// Hands `file` to the system to open in the application it gives its kind, and calls `answered` with whether
    /// one took it.
    func launch(_ file: ChosenFile, answered: @escaping (Bool) -> Void)

    /// Hands `address` to the system to open in the application it gives it, and calls `answered` with whether one
    /// took it.
    func launch(address: String, answered: @escaping (Bool) -> Void)
}

extension FileToolkit {
    /// Converts the platform relay's write result. Unknown failures must not invite a blind retry.
    public static func replacementResult(_ result: Result<[UInt8], ActFailure>) -> DocumentWriteError? {
        switch result {
        case .success: return nil
        case .failure(let failure):
            switch failure.reason {
            case "readOnly": return .readOnly
            case "accessLost": return .accessLost
            case "failed": return .failed
            default: return .outcomeUnknown
            }
        }
    }

    /// A toolkit that can only export a copy never writes the previous selection.
    public func replace(_ file: ChosenFile, contents: [UInt8], answered: @escaping (DocumentWriteError?) -> Void) {
        answered(.unsupported)
    }
}
