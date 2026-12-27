// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Canvas {
    /// Draws in local points when the canvas receives a size or its description changes.
    /// Capture values read in the view's body. The drawing runs after layout and must not write state.
    ///
    ///     Canvas { size in
    ///         Draw.fillRectangle(x: 0, y: 0, width: size.width / 2, height: size.height)
    ///     }
    ///     .height(32)
    public init(@DrawingBuilder drawing: @escaping @MainActor (Size) -> [DrawCommand]) {
        self.init(program: CanvasProgram { size, _, _, _ in drawing(size) })
    }

    /// Draws at the values the channels show together on a frame. A change to a sample or the size
    /// redraws the canvas without rebuilding the view. Declare motion on each binding.
    ///
    ///     @State var progress = 0.5
    ///     Canvas(sampling: $progress) { size, sample in
    ///         Draw.fillRectangle(x: 0, y: 0, width: size.width * sample.value, height: size.height)
    ///     }
    ///     .height(12)
    public init<First: ChannelValue, each More: ChannelValue>(
        sampling first: Binding<First>, _ more: repeat Binding<each More>,
        @DrawingBuilder drawing: @escaping @MainActor
            (Size, MotionSample<First>, repeat MotionSample<each More>) -> [DrawCommand]
    ) {
        var inputs = [SampledState(first).input]
        for binding in repeat each more { inputs.append(SampledState(binding).input) }
        self.init(program: CanvasProgram(inputs: inputs) { size, time, samples, _ in
            var index = 0
            func sample<T: ChannelValue>(_ type: T.Type) throws(Unsampled) -> MotionSample<T> {
                let lanes = samples[index]
                index += 1
                let sample = ChannelSample(value: lanes.value, destination: lanes.destination, velocity: lanes.velocity)
                guard let result = sample.motion(type, at: time) else { throw .silent }
                return result
            }
            return try? drawing(size, sample(First.self), repeat sample((each More).self))
        })
    }

    /// Draws a value as it moves under this canvas's motion law. Resizing reprojects the current
    /// value without starting another motion. Use sampling when another view shares the channel.
    public init<Value: ChannelValue>(
        value: Value, @DrawingBuilder drawing: @escaping @MainActor (Size, Value) -> [DrawCommand]
    ) {
        let input: (ThemeInForce) -> [Double]? = { theme in
            guard case .lanes(let values) = value.carried(in: theme) else { return nil }
            return values
        }
        let themed = (value as? any ThemedValue)?.wearsTheTheme == true
        self.init(program: CanvasProgram(valueType: ObjectIdentifier(Value.self), input: themed ? input : nil) { size, _, _, input in
            guard let input, let shown = Value(carried: .lanes(input)) else { return nil }
            return drawing(size, shown)
        })
        if let values = input(.current) { node.write(CanvasContract.input, values) }
    }

    private init(program: CanvasProgram) {
        node = Node(contract: CanvasContract.self)
        node.setProgram(CanvasContract.program, definition: program)
    }
}
