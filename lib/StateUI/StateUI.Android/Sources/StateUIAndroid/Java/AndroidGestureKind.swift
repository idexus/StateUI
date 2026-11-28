// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The closed vocabularies the Java relay numbers and this host alone speaks, each the mirror of its Java constants,
// name for name and number for number - `RelayVocabularyTests` reads both sides.
// Design: docs/design/platforms/android/jni.md#numbers-across

/// What the listener heard (`StateUIGestures`).
enum AndroidGestureKind: Int32 {
    case tapped = 0, pinched = 3, entered = 4, exited = 5, moved = 6, pressed = 7, released = 8, buttonPress = 9
}
