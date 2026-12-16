// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The outcome of replacing the contents of a file chosen in this session.
public enum DocumentWriteError: Int32, Error, Sendable, HostRepresentable {
    /// The provider denies writing.
    case readOnly = 1
    /// The application no longer holds the selected document.
    case accessLost
    /// The destination can export a copy only.
    case unsupported
    /// Another write to this document is already in progress.
    case conflict
    /// The write failed before the provider could change the file.
    case failed
    /// The provider may have written some or all of the bytes. Check before retrying.
    case outcomeUnknown
}
