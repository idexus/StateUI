// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a press of a question answers (`StateUIDialogs.answer`): its accepting button, its cancel, an action of
/// its list.
enum AndroidQuestionAnswer: Int32 {
    case accept = 0, cancel = 1, action = 2
}
