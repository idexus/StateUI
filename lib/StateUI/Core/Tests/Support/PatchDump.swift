// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The readable rendering of what the core hands a host: a patch, one element
// per line with its fields indented under it and its children deeper, and a
// batch of acts, one per line with its arguments under it - what a failing
// assertion prints, read off the typed patch a host applies.
//
// A closed vocabulary travels as its member NUMBER, so the dump spells the
// member wherever a property key says which vocabulary the number belongs to:
// `lineBreak: enum tailTruncation(4)`. A number with no key over it - an act's
// argument, a value nested in a list - is printed bare. The spellings come
// from the library's own enums, so the dump can lack a vocabulary but never
// misspell one.

@_spi(Host) @testable import StateUI

enum PatchDump {
    /// A patch and everything under it.
    @MainActor static func text(_ patch: HostPatch) -> String {
        var out = ""
        write(patch, depth: 0, into: &out)
        return out
    }

    /// A batch of acts, each with its completion when it has one.
    static func text(_ calls: [HostActCall]) -> String {
        var out = ""

        for call in calls {
            out += call.act.name
            if let completion = call.completion {
                out += " completion=\(completion)"
            }
            out += "\n"

            for argument in call.arguments {
                out += "  " + line(for: argument) + "\n"
            }
        }

        return out
    }

    private static func attachment(_ entry: HostStateAttachment) -> String {
        let kind = entry.laneKind.map { String(describing: $0) } ?? "text"
        let lane = entry.lane.map(String.init) ?? "all"
        return "\(entry.state) \(entry.direction) \(entry.door) \(kind)[\(lane)]"
    }

    @MainActor private static func write(_ patch: HostPatch, depth: Int, into out: inout String) {
        let indent = String(repeating: "  ", count: depth)

        var head = indent + patch.type.name + " " + spelled(patch.id)
        if patch.replace { head += " replace" }
        if patch.fresh { head += " fresh" }
        if patch.scopedIdentity { head += " scoped" }
        if let wraps = patch.wrapsContent { head += " wraps=\(wraps)" }
        if case .changed(let children) = patch.children { head += " changed(\(children.count))" }
        if let placement = patch.layoutMotion { head += moving(placement) }
        if case .arranged(let children) = patch.children { head += " arranged(\(children.count))" }
        out += head + "\n"

        if let key = patch.menuKey { out += indent + "  menuKey: \(key)\n" }

        for key in patch.properties.keys.sorted() {
            out += indent + "  \(key.name): \(line(for: patch.properties[key]!, under: key.name, in: patch.type))\n"
        }

        for key in patch.describedMotions.keys.sorted() {
            out += indent + "  \(key.name) \(traveling(patch.describedMotions[key]!.law))\n"
        }

        func field(_ value: String) { out += indent + "  " + value + "\n" }
        if case .replace(let inputs)? = patch.consumed {
            field("consumed " + inputs.map(attachment).joined(separator: ","))
        }
        switch patch.canvas {
        case .replace(let canvas): field("canvas " + canvas.inputs.map(attachment).joined(separator: ","))
        case .clear: field("canvas cleared")
        case nil: break
        }
        switch patch.layout {
        case .replace(let layout):
            field("layout \(layout.slot) revision \(layout.revision) measure=\(layout.measure != nil)")
            for axis in layout.axes {
                field("axis \(axis.lane) \(axis.segments) \(String(describing: axis.turn))")
            }
        case .clear: field("layout cleared")
        case nil: break
        }
        switch patch.interaction {
        case .replace(let interaction):
            field("interaction press=\(interaction.press != nil) drag=\(interaction.drag != nil)")
            for value in interaction.values {
                field("state \(value.state)[\(value.lane)] \(value.gesture) \(value.low)...\(value.high) "
                    + "reversed=\(value.reversed) periodic=\(value.periodic)")
            }
        case .clear: field("interaction cleared")
        case nil: break
        }
        if case .replace(let request)? = patch.frames {
            if let request {
                field("frames keyed=\(request.key != nil) collects=\(request.collects != nil) "
                    + "items=\(request.items != nil) preserve=\(request.preserveItem) deliver=\(request.deliver != nil)")
            } else {
                field("frames cleared")
            }
        }
        if case .cover(let covered)? = patch.driven {
            field("cover " + covered.map(\.name).joined(separator: ","))
        }
        if case .replace(let driven, let covered)? = patch.driven {
            if !covered.isEmpty { field("covered " + covered.map(\.name).joined(separator: ",")) }
            let all = driven.keys
                .sorted { ($0.name, driven[$0]!.door.rawValue) < ($1.name, driven[$1]!.door.rawValue) }
                .map { key in
                    let entry = driven[key]!
                    return "\(key.name)<-\(attachment(entry))"
                }

            out += indent + "  driven " + (all.isEmpty ? "none" : all.joined(separator: " ")) + "\n"
        }

        if !patch.clearedProperties.isEmpty {
            out += indent + "  clears \(patch.clearedProperties.map(\.name).joined(separator: " "))\n"
        }

        if case .replace(let events)? = patch.events {
            let all = events.keys.sorted().map { "\($0.name)=\(events[$0]!)" }
            field(all.isEmpty ? "events cleared" : "on " + all.joined(separator: " "))
        }

        switch patch.children {
        case .unchanged:
            break
        case .changed(let children), .arranged(let children):
            for child in children {
                write(child, depth: depth + 1, into: &out)
            }
        }
    }

    private static func spelled(_ id: ElementID) -> String {
        switch id {
        case .numbered(let value): String(value)
        case .named(let value): "\"\(value)\""
        }
    }

    /// How a layout moves its children, said after the element's identity.
    private static func moving(_ placement: HostLayoutMotion) -> String {
        var said = ""
        let lanes = placement.lanes.rawValue

        if lanes != 15 {
            var held: [String] = []

            if lanes & 1 == 0 { held.append("x") }
            if lanes & 2 == 0 { held.append("y") }
            if lanes & 4 == 0 { held.append("width") }
            if lanes & 8 == 0 { held.append("height") }

            said += " holding \(held.joined(separator: "+")) still"
        }

        switch placement.law.kind {
        case .inherited: return said + " moves as the application does"
        case .spring(let milliseconds, _): return said + " moves on a spring over \(milliseconds)ms"
        case .eased(let milliseconds, let curve): return said + " moves over \(milliseconds)ms \(curve)"
        case .glide(let milliseconds): return said + " glides within \(milliseconds)ms"
        case .none, .custom: return said + " moves at once"
        }
    }

    /// How one property travels to the value the line above it states.
    private static func traveling(_ law: MotionLaw) -> String {
        switch law.kind {
        case .spring(let milliseconds, let damping): "springs over \(milliseconds)ms, damping \(damping)"
        case .eased(let milliseconds, let curve): "travels over \(milliseconds)ms \(curve)(\(curve.rawValue))"
        case .glide(let milliseconds): "glides within \(milliseconds)ms"
        case .inherited, .none, .custom: "travels over 0ms \(Easing.cubicOut)(\(Easing.cubicOut.rawValue))"
        }
    }

    /// One value's line: the leading word is the arm it takes, so a `string`
    /// and a `name` of the same text are told apart. `key` is the property it
    /// was written under, the only thing that can say which vocabulary a
    /// member number belongs to.
    static func line(for value: MemberValue, under key: String? = nil, in element: NodeType? = nil) -> String {
        switch value {
        case .bool(let flag):
            return flag ? "true" : "false"
        case .number(let number):
            return "number \(spelled(number))"
        case .string(let text):
            return "string \"\(text)\""
        // `[]` rather than nothing: a line ending in a space reads as no
        // value at all.
        case .numbers(let numbers):
            guard !numbers.isEmpty else { return "numbers []" }
            return "numbers " + numbers.map(spelled).joined(separator: ",")
        case .strings(let strings):
            guard !strings.isEmpty else { return "strings []" }
            return "strings " + strings.map { "\"\($0)\"" }.joined(separator: ",")
        case .bytes(let bytes):
            guard !bytes.isEmpty else { return "bytes []" }
            return "bytes " + bytes.map(hex2).joined()
        case .name(let name):
            return "name \"\(name)\""
        case .enumeration(let member):
            guard let spelling = key.flatMap({ spelling(of: member, under: $0, in: element) }) else {
                return "enum \(member)"
            }
            return "enum \(spelling)(\(member))"
        case .nothing:
            return "nothing"
        case .color(let red, let green, let blue, let alpha):
            return "color " + [alpha, red, green, blue].map(hex2).joined()
        case .values(let values):
            return "values [" + values.map { line(for: $0) }.joined(separator: ", ") + "]"
        // A node's own value; the differ picks one half before a host sees it.
        case .themed(let light, let dark):
            return "themed [" + line(for: light) + ", " + line(for: dark) + "]"
        case .systemColor(let role, let alpha):
            return "systemColor \(role) " + hex2(alpha)
        }
    }

    // MARK: - What a member number means

    /// The spelling of one member of a closed vocabulary, given the property
    /// key it was written under: `(4, "lineBreak")` is `tailTruncation` - and
    /// the element, for a name two elements give two vocabularies (a map's
    /// `type` and a marker's). The
    /// keys are `PropertyKey`'s own members, so a renamed property is a compile error
    /// here. Nil for a key not listed or a number the vocabulary lacks, both of
    /// which print the bare number.
    static func spelling(of member: Int32, under key: String, in element: NodeType? = nil) -> String? {
        switch key {
        // The view tiers and the text mixins.
        case PropertyKey.horizontalAlignment.name:
            return spelled(member, as: HorizontalAlignment.self)
        case PropertyKey.verticalAlignment.name:
            return spelled(member, as: VerticalAlignment.self)
        case PropertyKey.horizontalTextAlignment.name:
            return spelled(member, as: TextAlignment.self)
        case PropertyKey.verticalTextAlignment.name:
            return spelled(member, as: VerticalTextAlignment.self)
        case PropertyKey.lineBreak.name:
            return spelled(member, as: LineBreak.self)
        case PropertyKey.textCase.name:
            return spelled(member, as: TextCase.self)
        case PropertyKey.textRole.name:
            return spelled(member, as: TextRole.self)
        case PropertyKey.fontWeight.name:
            return spelled(member, as: FontWeight.self)
        case PropertyKey.contentMode.name:
            return spelled(member, as: ContentMode.self)
        case PropertyKey.iconSide.name:
            return spelled(member, as: IconSide.self)
        case MapContract.imagery.token.name:
            return spelled(member, as: MapImagery.self)
        case MapMarkerContract.role.token.name:
            return spelled(member, as: MapMarkerRole.self)
        case PropertyKey.layoutDirection.name:
            return spelled(member, as: LayoutDirection.self)
        case PropertyKey.accessibilityHeading.name:
            return spelled(member, as: AccessibilityHeadingLevel.self)

        // The inputs.
        case PropertyKey.inputPurpose.name:
            return spelled(member, as: InputPurpose.self)
        case PropertyKey.submitLabel.name:
            return spelled(member, as: SubmitLabel.self)

        // Scrolling, and the pages.
        case PropertyKey.orientations.name:
            return spelled(member, asBitsOf: [
                ("none", 0), ("horizontal", Orientations.horizontal.rawValue),
                ("vertical", Orientations.vertical.rawValue),
            ])
        case PropertyKey.horizontalScrollIndicator.name, PropertyKey.verticalScrollIndicator.name:
            return spelled(member, as: ScrollIndicatorVisibility.self)
        case ScrollEdgeContract.look.token.name:
            return spelled(member, as: ScrollEdgeLook.self)
        case PropertyKey.position.name:
            return spelled(member, as: ToolbarPosition.self)
        case ToolbarSearchFieldContract.collapses.token.name:
            return spelled(member, as: SearchCollapse.self)
        case PropertyKey.pane.name:
            return spelled(member, as: SidebarViewPane.self)
        case PropertyKey.barEdge.name:
            return spelled(member, as: ToolbarEdge.self)

        // The shapes and the map.
        case PropertyKey.lineCap.name:
            return spelled(member, as: LineCap.self)
        case PropertyKey.lineJoin.name:
            return spelled(member, as: LineJoin.self)
        case PropertyKey.fillRule.name:
            return spelled(member, as: FillRule.self)

        // The bit sets: an OptionSet's members are static properties nothing
        // can enumerate, so their names are written out here.
        case PropertyKey.fontAttributes.name:
            return spelled(member, asBitsOf: [
                ("[]", 0),
                ("italic", FontAttributes.italic.rawValue),
            ])
        case PropertyKey.textDecorations.name:
            return spelled(member, asBitsOf: [
                ("[]", 0),
                ("underline", TextDecorations.underline.rawValue),
                ("strikethrough", TextDecorations.strikethrough.rawValue),
            ])
        case PropertyKey.swipeDirections.name:
            return spelled(member, asBitsOf: [
                ("right", ScreenDirection.right.rawValue),
                ("left", ScreenDirection.left.rawValue),
                ("up", ScreenDirection.up.rawValue),
                ("down", ScreenDirection.down.rawValue),
                ("all", ScreenDirections.all.rawValue),
            ])
        case PropertyKey.ignoresSafeArea.name:
            return spelled(member, asBitsOf: [
                ("[]", 0),
                ("start", SafeAreaEdges.start.rawValue),
                ("top", SafeAreaEdges.top.rawValue),
                ("end", SafeAreaEdges.end.rawValue),
                ("bottom", SafeAreaEdges.bottom.rawValue),
                ("horizontal", SafeAreaEdges.horizontal.rawValue),
                ("vertical", SafeAreaEdges.vertical.rawValue),
                ("all", SafeAreaEdges.all.rawValue),
            ])

        default:
            return nil
        }
    }

    /// One member of a vocabulary the library declares, read off its enum.
    static func spelled<Vocabulary: RawRepresentable>(
        _ member: Int32,
        as vocabulary: Vocabulary.Type
    ) -> String? where Vocabulary.RawValue == Int32 {
        Vocabulary(rawValue: member).map { String(describing: $0) }
    }

    /// One member of a vocabulary the library keeps internal - the names in
    /// declaration order, the number being the index.
    static func spelled(_ member: Int32, amongst names: [String]) -> String? {
        names.indices.contains(Int(member)) ? names[Int(member)] : nil
    }

    /// A bit set's bits, named: 3 under `fontAttributes` is `bold|italic`. A
    /// whole-set match comes first, so `all` never reads as its four bits; a
    /// bit no member accounts for answers nil rather than half a spelling.
    private static func spelled(
        _ bits: Int32,
        asBitsOf members: [(name: String, bits: Int32)]
    ) -> String? {
        if let whole = members.first(where: { $0.bits == bits }) { return whole.name }

        var covered: Int32 = 0
        var named: [String] = []

        for member in members where member.bits != 0
            && member.bits & (member.bits - 1) == 0
            && bits & member.bits == member.bits {
            named.append(member.name)
            covered |= member.bits
        }

        guard covered == bits, !named.isEmpty else { return nil }
        return named.joined(separator: "|")
    }

    /// One channel as two uppercase hex digits, so a color reads the way it
    /// was written, alpha first.
    private static func hex2(_ value: UInt8) -> String {
        let digits = Array("0123456789ABCDEF")
        return String([digits[Int(value >> 4)], digits[Int(value & 0xF)]])
    }

    /// A whole number without its ".0", everything else as Swift spells it.
    static func spelled(_ number: Double) -> String {
        if number.isFinite, number == number.rounded(), abs(number) < 1e15 {
            return String(Int64(number))
        }
        return "\(number)"
    }
}
