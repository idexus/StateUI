// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

enum Paint {
    private static func pair(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(light: Color(hex: light), dark: Color(hex: dark))
    }

    static let page = pair(0xf2f5f2, 0x0c1413)
    static let card = pair(0xffffff, 0x172320)
    static let ink = pair(0x173b33, 0xeff8f4)
    static let muted = pair(0x5b716a, 0xaac0b9)
    static let accent = pair(0x11684f, 0x87e2bc)
    static let tint = pair(0xe2f2e9, 0x214438)
    static let field = pair(0xf2f6f3, 0x253632)
    static let edge = pair(0xe0e9e4, 0x344640)
    static let rust = pair(0xb43e1d, 0xffaa83)
    static let clear = Color(hex: 0, opacity: 0)

    static func color(_ category: Category) -> Color {
        switch category {
        case .gear: pair(0x188068, 0x60cea6)
        case .clothing: pair(0x6786c4, 0x97b9ff)
        case .food: pair(0xed9b43, 0xffc577)
        case .personal: pair(0xad79a0, 0xe6a3d8)
        }
    }
}

@MainActor enum AppStyles {
    static var sheet: StyleSheet {
        StyleSheet {
            Style<Text>().textColor(Paint.ink).font(.size(15).weight(.medium))
            Style<Button>()
                .textColor(Paint.ink).background(Paint.field).shape(.roundedRectangle(10))
                .font(.size(14).weight(.semibold)).padding(0)
                .controlState(.pressed) { $0.opacity(0.7) }
            Style<TextField>()
                .textColor(Paint.ink).background(Paint.field).shape(.roundedRectangle(10))
        }
    }
}
