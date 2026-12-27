// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The drawing a canvas computes at its current size and the values shown on a frame.
@MainActor public struct CanvasProgram {
    struct Stamp: Equatable {
        let revision: UInt64
        let theme: ThemeInForce
        let valueType: ObjectIdentifier?
    }

    private static var next: UInt64 = 0
    private let revision: UInt64
    let valueType: ObjectIdentifier?
    let inputs: [SampledChannel]
    let input: ((ThemeInForce) -> [Double]?)?
    private let drawing: (Size, Double, [ChannelSample], [Double]?) -> [DrawCommand]?

    init(
        inputs: [SampledChannel] = [], valueType: ObjectIdentifier? = nil,
        input: ((ThemeInForce) -> [Double]?)? = nil,
        drawing: @escaping (Size, Double, [ChannelSample], [Double]?) -> [DrawCommand]?
    ) {
        Self.next &+= 1
        revision = Self.next
        self.inputs = inputs
        self.valueType = valueType
        self.input = input
        self.drawing = drawing
    }

    func stamp() -> Stamp {
        let info = StandardEnvironment.application.info
        let theme = ThemeInForce(theme: info.theme, accent: info.accentColor, text: info.color(of: .text))
        return Stamp(revision: revision, theme: theme, valueType: valueType)
    }

    func host() -> HostCanvasProgram {
        let attachments = inputs.compactMap { input -> HostStateAttachment? in
            guard let image = input.channel.image() else { return nil }
            return HostStateAttachment(
                state: Renderer.shared.number(for: image), direction: .inOut, door: .animated,
                laneKind: input.channel.laneKind, lane: input.lane)
        }
        let complete = attachments.count == inputs.count
        if !complete { complain("Canvas received a binding with no motion channel. A host feed cannot be sampled.") }
        let readers = inputs.map(\.sample)
        return HostCanvasProgram(inputs: attachments, samples: {
            let frame = readers.compactMap { $0() }
            return !complete || frame.count == readers.count ? frame : nil
        }) { [drawing] size, time, samples, input in
            guard complete else { return .values([]) }
            guard let commands = FrameArithmetic.run(as: .canvas, { drawing(size, time, samples, input) }) else { return nil }
            let value = commands.memberValue
            return value.isThemed ? value.resolvingTheme() : value
        }
    }
}
