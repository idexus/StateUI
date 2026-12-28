// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension ReferenceIndex {
    /// Short routes through a group of overloads, only when this checkout offers those forms.
    static func choices(
        for receiver: String, requested: String, available: [String: Set<String>]
    ) -> [String] {
        let own = available[receiver] ?? []
        let member = requested.prefix { $0 != "(" }
        switch receiver {
        case "Button" where member.isEmpty || member == "init":
            guard own.isSuperset(of: ["init(_:action:)", "init(action:label:)", "init(_:policy:action:content:)"]) else { return [] }
            return [
                "Use the words directly, or label: for one Label with its icon.",
                "An action that awaits takes policy:. Use .through(gate) to share work.",
                "Use content: for custom views inside the button."
            ]
        case "Canvas" where member.isEmpty || member == "init":
            guard own.isSuperset(of: ["init(drawing:)", "init(value:drawing:)", "init(sampling:_:drawing:)"]) else { return [] }
            return [
                "Use Canvas { ... } for commands, or Canvas { size in ... } to fit the room.",
                "Use value: to animate a value here or sampling: to read a shared channel on each frame."
            ]
        case "TestWindow" where member.isEmpty || member == "init":
            guard own.isSuperset(of: ["init(motionLaw:clock:_:)", "init(configuration:motionLaw:clock:_:)"]) else { return [] }
            return ["Use TestWindow { ... } for a page. Add configuration: for measurements or services and clock: to control time."]
        case "MotionChannel" where member == "move":
            guard own.isSuperset(of: ["move(to:)", "move(to:_:)"]) else { return [] }
            return ["Use move(to:) for the declared law. Supply a law as the second argument for this move only."]
        default:
            return []
        }
    }
}
