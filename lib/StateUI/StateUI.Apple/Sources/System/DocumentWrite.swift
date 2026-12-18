// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@_spi(Host) import StateUI

/// A coordinated write to an existing file returned by a document picker.
@_spi(Host) public enum DocumentWrite {
    /// Asks the provider to coordinate replacement and leaves other edits outside this operation.
    @concurrent public static func replace(_ file: ChosenFile, with bytes: [UInt8]) async -> DocumentWriteError? {
        let url = URL(fileURLWithPath: file.address)
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        var error: NSError?
        var failure: DocumentWriteError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &error) { place in
            guard FileManager.default.fileExists(atPath: place.path) else { failure = .accessLost; return }
            guard FileManager.default.isWritableFile(atPath: place.path) else { failure = .readOnly; return }
            // Written beside and renamed over: a write that fails leaves the document as it was.
            do { try Data(bytes).write(to: place, options: .atomic) }
            catch { failure = .failed }
        }
        if error != nil { return .accessLost }
        return failure
    }
}
