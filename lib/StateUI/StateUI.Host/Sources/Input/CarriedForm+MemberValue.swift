// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

@_spi(Host) extension CarriedForm {
    /// The value a state takes from what a control reported: words as text, a flag, a number, numbers, a choice
    /// or a color's channels as fractions of full as lanes; nil for what no state carries.
    public init?(carrying value: MemberValue) {
        switch value {
        case .string(let text): self = .string(text)
        case .name(let name): self = .string(name)
        case .bool(let flag): self = .lanes([flag ? 1 : 0])
        case .number(let number): self = .lanes([number])
        case .numbers(let numbers): self = .lanes(numbers)
        case .enumeration(let choice): self = .lanes([Double(choice)])
        case .color(let red, let green, let blue, let alpha):
            self = .lanes([red, green, blue, alpha].map(ColorComponent.fraction))
        default: return nil
        }
    }
}
