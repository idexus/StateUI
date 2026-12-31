// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The outcome of replacing the contents of a file chosen in this session.
public enum DocumentWriteError: Int32, Error, Sendable, HostRepresentable {
    /// The provider denies writing.
    case readOnly = 1
    /// The application no longer holds the selected document.
    case accessLost = 2
    /// The destination can export a copy only.
    case unsupported = 3
    /// Another `replaceContents(_:)` of this document is already in progress; a save dialog's write is not counted.
    case conflict = 4
    /// The write failed before the provider could change the file.
    case failed = 5
    /// The provider may have written some or all of the bytes. Check before retrying.
    case outcomeUnknown = 6
}
