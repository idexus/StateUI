// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

enum Ink {
    static let page = Color(hex: 0x0d0f1b)
    static let card = Color(hex: 0x181b2e)
    static let raised = Color(hex: 0x252941)
    static let edge = Color(hex: 0x323751)
    static let light = Color(hex: 0xf6f7ff)
    static let subtle = Color(hex: 0xb5bdd8)
    static let lilac = Color(hex: 0xbfaaff)
    static let accent = Color(hex: 0xaea0ff)
    static let blue = Color(hex: 0x89c7ff)
    static let glow = Color(hex: 0xffdb91)
    static let green = Color(hex: 0x96ded4)
    static let ripple = MotionLaw.spring(response: .milliseconds(310), damping: 0.79)
    static let fade = MotionLaw.eased(.milliseconds(240), curve: .cubicOut)
}

@MainActor enum AppStyles {
    static var sheet: StyleSheet {
        StyleSheet {
            Style<Text>()
                .textColor(Ink.light)
                .font(.size(16).weight(.medium))
            Style<Button>()
                .textColor(Ink.light)
                .background(Ink.raised)
                .shape(.roundedRectangle(12))
                .font(.size(16).weight(.semibold))
                .padding(0)
                .controlState(.pressed) { $0.scale(0.94) }
        }
    }
}
