// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The last complete projection of a canvas program. Time alone never invalidates it.
@MainActor
final class CanvasPresentation {
    let program: HostCanvasProgram
    private var size: Size?
    private var samples: [HostChannelLanes] = []
    private var input: [Double]?

    init(_ program: HostCanvasProgram) {
        self.program = program
    }

    func draw(size: Size, in tree: MountedTree, input: [Double]?, time: Double) -> MemberValue? {
        guard size.width > 0, size.height > 0, size.width.isFinite, size.height.isFinite else {
            self.size = nil
            samples = []
            return .values([])
        }
        var values: [HostChannelLanes] = []
        values.reserveCapacity(program.inputs.count)
        for source in program.inputs {
            guard let whole = tree.stateChannels.standing(source.state) else { return nil }
            if let lane = source.lane {
                guard whole.value.indices.contains(lane), whole.destination.indices.contains(lane),
                      whole.velocity.indices.contains(lane) else { return nil }
                values.append(HostChannelLanes(
                    value: [whole.value[lane]], destination: [whole.destination[lane]], velocity: [whole.velocity[lane]],
                    law: whole.law, completion: nil, stopped: 0))
            } else {
                values.append(whole)
            }
        }
        if self.size == size, self.input == input, samples.elementsEqual(values, by: {
            $0.value == $1.value && $0.destination == $1.destination && $0.velocity == $1.velocity
        }) { return nil }
        guard let commands = program.draw(size, time, values, input) else { return nil }
        self.size = size
        self.input = input
        samples = values
        return commands
    }
}

extension MountedElement {
    func drawCanvas(at time: Double) {
        guard lifecycle == .active, let tree, let canvas, let room = laidOutRoom else { return }
        let size = Size(width: room.width, height: room.height)
        guard let value = canvas.draw(size: size, in: tree, input: value(.input)?.numbers, time: time),
              value != canvasDrawing else { return }
        canvasDrawing = value
        native.presentFrame([.drawing])
    }
}

extension HostRecord {
    /// Canvas programs and their value input are realized by the shared presentation tree.
    public static let canvas: [HostRecord] = [.complete(CanvasContract.program), .complete(CanvasContract.input)]
}
