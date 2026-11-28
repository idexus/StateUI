// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What an engine answers about its next cycle. This library's own.
///
/// The words are about work, not movement: an engine with more to do answers
/// `.again` whether or not anything it touches is moving.
public enum EngineAnswer: Sendable {
    /// Run me again next cycle, whether or not anything I follow is written:
    /// there is more to do.
    case again

    /// Nothing more to do until a state I follow is written.
    case wait
}
