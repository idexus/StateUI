// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `LayoutContract` on a host: each view stands where the arithmetic puts it - one made with the layout sets
/// out from its shared partner onto that place - the arithmetic is handed the room
/// the layout was given and handed it again when it changes, measures its views as they stand by themselves and again
/// when one is sized anew, the layout takes no size from its views but the one it measures, the phase the
/// program sends travels there and is awaited - each axis of it on its own - a view under a press goes to the hand
/// and is dismissed let go far enough, and a layout mirrored right to left stands its views and hears the hand
/// turned about its middle. What a hand does to the number its interaction names is the View tier's.
@_spi(Host) public enum LayoutFamily: ConformanceFamily {
    public static let name = "Layout"

    public static var cases: [ConformanceCase] {
        [
            MemberCases.standsAlone("Layout"),
            ConformanceCase("eachViewStandsWhereItsArithmeticPutsIt", proves: [
                VerdictSubject(LayoutContract.self), VerdictSubject(LayoutContract.layout),
            ]) { s in
                let (first, second) = (Received<[Double]>(), Received<[Double]>())
                s.start {
                    VStack {
                        Layout([0, 1], parameters: State(wrappedValue: 0.0).projectedValue) { index in
                            Rectangle()
                                .fill(index == 0 ? .red : .blue)
                                .onEvent(ViewContract.layoutFrameChanged) { (index == 0 ? first : second).values.append($0) }
                        } placements: { _, _ in
                            [Placement(Rect(x: 0, y: 0, width: 20, height: 10)), Placement(Rect(x: 30, y: 10, width: 20, height: 20))]
                        }
                        .width(60).height(40)
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }

                // The second's corner from the first's: where the layout itself stands in the window is no matter.
                let apart = {
                    guard let one = first.values.last.map(ViewFrameReport.inContent),
                          let two = second.values.last.map(ViewFrameReport.inContent)
                    else { return [Double]() }
                    return [two[0] - one[0], two[1] - one[1]]
                }
                s.settle { apart() == [30, 10] }
                s.expect(first.values.last.map(ViewFrameReport.size), [20, 10], "the first at the size its placement gives")
                s.expect(second.values.last.map(ViewFrameReport.size), [20, 20], "the second at its own")
                s.expect(apart(), [30, 10], "and where the second's placement stands it from the first")
            },
            ConformanceCase("aViewMadeWithItSetsOutFromItsPartnerOntoItsPlace", proves: [
                VerdictSubject(LayoutContract.self), VerdictSubject(LayoutContract.layout),
            ], needs: [
                VerdictSubject(ViewContract.transitionID, on: RectangleContract.self),
                VerdictSubject(ViewContract.presentationFrameChanged, on: RectangleContract.self),
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            ]) { s in
                let clock = DriverClock()
                let opened = State(wrappedValue: true)
                let drawn = Received<[Double]>()
                let way = MotionLaw.eased(.milliseconds(400), curve: .linear)
                s.start(clock: clock) {
                    VStack {
                        Button("Back") { opened.wrappedValue = false }.id("back")
                        VStack {
                            if opened.wrappedValue {
                                Rectangle().fill(.red).transitionID(1).width(100).height(60).motionLaw(way)
                            } else {
                                Layout([1, 2], parameters: State(wrappedValue: 0.0).projectedValue) { card in
                                    Rectangle()
                                        .fill(.blue)
                                        .transitionID(card)
                                        .motionLaw(way)
                                        .onEvent(ViewContract.presentationFrameChanged) {
                                            if card == 1 { drawn.values.append($0) }
                                        }
                                } placements: { _, _ in
                                    [Placement(Rect(x: 10, y: 10, width: 40, height: 40)),
                                     Placement(Rect(x: 60, y: 10, width: 40, height: 40))]
                                }
                                .width(120).height(80)
                            }
                        }
                        .alignment(horizontal: .start, vertical: .top)
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }
                s.frames(of: clock, until: 200)

                // The layout is laid out before the display's frame asks its program: its first pass asks it.
                try s.perform(.activate, on: s.element("back"))
                s.settle { !drawn.values.isEmpty }
                let first = drawn.values.first.map(ViewFrameReport.size) ?? []
                s.expect(first.map { $0.rounded() }, [100, 60], "it sets out as large as its partner was drawn")

                s.frames(of: clock, until: 1_400)
                s.settle { drawn.values.last.map(ViewFrameReport.size) == [40, 40] }
                s.expect(drawn.values.last.map(ViewFrameReport.size), [40, 40], "and lands on the place its arithmetic gives it")
            },
            ConformanceCase("itsArithmeticIsHandedItsRoomAgainWhenItChanges", proves: [
                VerdictSubject(LayoutContract.self), VerdictSubject(LayoutContract.layout),
            ]) { s in
                let rooms = Received<Rect>()
                let width = State(wrappedValue: 60.0)
                s.start {
                    VStack {
                        Layout([0], parameters: State(wrappedValue: 0.0).projectedValue) { _ in
                            Rectangle()
                                .fill(.red)
                        } placements: { context, _ in
                            rooms.values.append(context.bounds)
                            return [Placement(Rect(x: 0, y: 0, width: 10, height: 10))]
                        }
                        .width(width.projectedValue).height(40)
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }

                s.settle { rooms.values.last == Rect(x: 0, y: 0, width: 60, height: 40) }
                s.expect(rooms.values.last, Rect(x: 0, y: 0, width: 60, height: 40), "the room it was given, from its own top left")

                width.wrappedValue = 90
                s.settle { rooms.values.last == Rect(x: 0, y: 0, width: 90, height: 40) }
                s.expect(rooms.values.last, Rect(x: 0, y: 0, width: 90, height: 40), "and the new room it was given")
            },
            ConformanceCase("itHasNoSizeOfItsOwn", proves: [VerdictSubject(LayoutContract.self)]) { s in
                let (above, below) = (Received<[Double]>(), Received<[Double]>())
                s.start {
                    VStack {
                        Rectangle()
                            .fill(.blue)
                            .width(20)
                            .height(10)
                            .onEvent(ViewContract.layoutFrameChanged) { above.values.append($0) }
                        Layout([0], parameters: State(wrappedValue: 0.0).projectedValue) { _ in
                            Rectangle()
                                .fill(.red)
                                .width(40)
                                .height(40)
                        } placements: { context, _ in
                            [Placement(context.bounds)]
                        }
                        Rectangle()
                            .fill(.green)
                            .width(20)
                            .height(10)
                            .onEvent(ViewContract.layoutFrameChanged) { below.values.append($0) }
                    }
                    .spacing(0)
                    .alignment(horizontal: .start, vertical: .top)
                }

                // How far below the first view the last stands: the first's height alone where the layout between
                // them takes none.
                let apart = {
                    guard let one = above.values.last.map(ViewFrameReport.inContent),
                          let two = below.values.last.map(ViewFrameReport.inContent)
                    else { return -1.0 }
                    return two[1] - one[1]
                }
                s.settle { apart() == 10 }
                s.expect(apart(), 10, "the view below right under the one above, whatever the layout's view needs")
            },
            ConformanceCase("itsArithmeticMeasuresItsViews", proves: [
                VerdictSubject(LayoutContract.self), VerdictSubject(LayoutContract.layout),
            ]) { s in
                let (first, second) = (Received<[Double]>(), Received<[Double]>())
                let width = State(wrappedValue: 40.0)
                s.start {
                    VStack {
                        Layout([0, 1], parameters: State(wrappedValue: 0.0).projectedValue) { index in
                            if index == 0 {
                                Rectangle()
                                    .fill(.red)
                                    .width(width.projectedValue)
                                    .height(20)
                                    .onEvent(ViewContract.layoutFrameChanged) { first.values.append($0) }
                            } else {
                                Rectangle()
                                    .fill(.blue)
                                    .width(24)
                                    .height(30)
                                    .onEvent(ViewContract.layoutFrameChanged) { second.values.append($0) }
                            }
                        } placements: { context, _ in
                            // Side by side, six points apart, each at the size it measures.
                            var across = 0.0
                            return context.subviews.map { view in
                                let size = view.sizeThatFits()
                                defer { across += size.width + 6 }
                                return Placement(Rect(x: across, y: 0, width: size.width, height: size.height))
                            }
                        }
                        .width(200).height(60)
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }

                let apart = {
                    guard let one = first.values.last.map(ViewFrameReport.inContent),
                          let two = second.values.last.map(ViewFrameReport.inContent)
                    else { return [Double]() }
                    return [two[0] - one[0], two[1] - one[1]]
                }
                s.settle { apart() == [46, 0] && first.values.last.map(ViewFrameReport.size) == [40, 20] }
                s.expect(first.values.last.map(ViewFrameReport.size), [40, 20], "the first at the size it measures")
                s.expect(second.values.last.map(ViewFrameReport.size), [24, 30], "the second at its own")
                s.expect(apart(), [46, 0], "the second after the first's width")

                // A view sized anew is measured again, and the layout worked out by it - on every frame of the
                // way to its new size, so the case waits for the way's end.
                width.wrappedValue = 70
                s.settle { apart() == [76, 0] && first.values.last.map(ViewFrameReport.size) == [70, 20] }
                s.expect(first.values.last.map(ViewFrameReport.size), [70, 20], "the first at its new size")
                s.expect(apart(), [76, 0], "and the second after it")
            },
            ConformanceCase("aViewOnlyMeasuredIsMeasuredButNeitherShownNorReached", proves: [
                VerdictSubject(LayoutContract.self), VerdictSubject(LayoutContract.layout),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                // Two variants: the wide one stands where it fits, else the narrow one - chosen by the wide one's
                // own measure, taken while it stands only measured. A host measuring a hidden view as nothing would
                // choose the wide one at any width.
                let width = State(wrappedValue: 120.0)
                s.start {
                    VStack {
                        Layout([0, 1], parameters: State(wrappedValue: 0.0).projectedValue) { index in
                            if index == 0 {
                                Button("Wide") {}.width(150).height(30).id("wide")
                            } else {
                                Button("Narrow") {}.width(60).height(30).id("narrow")
                            }
                        } placements: { context, _ in
                            let wide = context.subviews[0].sizeThatFits()
                            let chosen = wide.width <= context.bounds.width ? 0 : 1
                            return context.subviews.indices.map { index in
                                guard index == chosen else { return .measureOnly }
                                let size = context.subviews[index].sizeThatFits()
                                return Placement(Rect(x: 0, y: 0, width: size.width, height: size.height))
                            }
                        }
                        .width(width.projectedValue).height(40)
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }
                for (room, chosen) in [(120.0, "narrow"), (150, "wide"), (149, "narrow"), (160, "wide"), (120, "narrow")] {
                    width.wrappedValue = room
                    let other = chosen == "wide" ? "narrow" : "wide"
                    try s.settle { try s.isShown(chosen) && !s.isShown(other) }
                    s.expect(try s.isShown(chosen), true, "at \(room) the \(chosen) one stands")
                    s.expect(try s.isShown(other), false, "at \(room) the \(other) one is only measured")
                    s.expect(try s.reaches(s.element(chosen), at: Point(x: 30, y: 15)), true, "and the one standing is reached")
                }
            },
            ConformanceCase("aViewMeasuresAsItStandsByItself", proves: [
                VerdictSubject(LayoutContract.self), VerdictSubject(LayoutContract.layout),
            ], needs: [VerdictSubject(TextContract.self)]) { s in
                let (alone, measured) = (Received<[Double]>(), Received<[Double]>())
                s.start {
                    VStack {
                        Text("Measured words")
                            .alignment(horizontal: .start)
                            .onEvent(ViewContract.layoutFrameChanged) { alone.values.append($0) }
                        Layout([0], parameters: State(wrappedValue: 0.0).projectedValue) { _ in
                            Text("Measured words")
                                .onEvent(ViewContract.layoutFrameChanged) { measured.values.append($0) }
                        } placements: { context, _ in
                            context.subviews.map { view in
                                let size = view.sizeThatFits()
                                return Placement(Rect(x: 0, y: 0, width: size.width, height: size.height))
                            }
                        }
                        .width(300).height(60)
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }

                // The same words: in the layout at the size they measure, beside it at the size they take.
                let alike = {
                    guard let one = alone.values.last.map(ViewFrameReport.size), one.count == 2, one[0] > 0,
                          let two = measured.values.last.map(ViewFrameReport.size), two.count == 2
                    else { return false }
                    return abs(one[0] - two[0]) <= 1 && abs(one[1] - two[1]) <= 1
                }
                s.settle { alike() }
                s.expect(
                    measured.values.last.map(ViewFrameReport.size).map { $0.map { $0.rounded() } },
                    alone.values.last.map(ViewFrameReport.size).map { $0.map { $0.rounded() } },
                    "words measured for a layout are as large as the same words standing alone")
            },
            ConformanceCase("itsMeasureIsHandedTheHeightTheTreeStates", proves: [
                VerdictSubject(LayoutContract.self), VerdictSubject(LayoutContract.layout),
            ]) { s in
                // Each layout says what its measure was handed for a height, and answers as tall: twenty where it
                // was handed none.
                let handed = Received<(String, Double?)>()
                let frames = Received<[Double]>()
                let room = State(wrappedValue: 70.0)
                @MainActor func probe(_ tag: String) -> Layout<[Int], Int, NoLayoutParameters> {
                    Layout([0]) { _ in
                        Rectangle().fill(.red)
                    } placements: { context in
                        [Placement(context.bounds)]
                    }
                    .measure { context in
                        handed.values.append((tag, context.proposal.height))
                        return Size(width: 50, height: context.proposal.height ?? 20)
                    }
                }
                s.start {
                    VStack {
                        probe("column")
                        HStack {
                            probe("row")
                            Rectangle().fill(.blue).width(20).height(30)
                        }
                        ScrollView { probe("scrolled") }.height(80)
                        probe("stated").height(60)
                        ZStack {
                            probe("layer")
                                .alignment(vertical: .top)
                                .onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }
                        }
                        .height(room.wrappedValue)
                    }
                    .spacing(0)
                }

                let last = { (tag: String) in handed.values.last { $0.0 == tag }.map(\.1) }
                let tall = { frames.values.last.map(ViewFrameReport.size).flatMap { $0.count == 2 ? $0[1] : nil } }
                s.settle { ["column", "row", "scrolled", "stated", "layer"].allSatisfy { last($0) != nil } && tall() == 70 }
                // What a toolkit decides - a column's share, a row's line, a scroller's axis - is no known height;
                // a stated one is, and so is the room of a ZStack stating its own.
                for tag in ["column", "row", "scrolled"] {
                    s.expect(last(tag), .some(nil), "\(tag): no height its toolkit hands is the layout's to read")
                }
                s.expect(last("stated"), .some(60), "its own stated height")
                s.expect(last("layer"), .some(70), "the height of the ZStack it stands in")
                s.expect(tall(), 70, "and the layout stands as tall as it answered")

                // The same width, another known height: the layout is measured again - at each height on the
                // ZStack's way, and at the one it comes to - and stands by the new one.
                room.wrappedValue = 100
                s.settle { last("layer") == .some(100) && tall() == 100 }
                s.expect(last("layer"), .some(100), "the ZStack's height written")
                s.expect(tall(), 100, "the layout measured again in the same width")
            },
            ConformanceCase("itStandsAsTallAsItMeasuresInTheWidthItIsLaidOutTo", proves: [
                VerdictSubject(LayoutContract.self), VerdictSubject(LayoutContract.layout),
            ]) { s in
                // Words three hundred points long: one line twenty tall, three lines where the room is narrower
                // than two hundred and fifty.
                let frames = Received<[Double]>()
                let widths = Received<Double>()
                let wide = State(wrappedValue: 200.0)
                s.start {
                    VStack {
                        Layout([0]) { _ in
                            Rectangle().fill(.red)
                        } placements: { context in
                            [Placement(context.bounds)]
                        }
                        .measure { context in
                            if let width = context.proposal.width { widths.values.append(width) }
                            let width = context.proposal.width ?? 300
                            return Size(width: min(300, width), height: width < 250 ? 60 : 20)
                        }
                        .onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }
                    }
                    .spacing(0)
                    .width(wide.wrappedValue)
                    .alignment(horizontal: .start, vertical: .top)
                }

                let size = { frames.values.last.map(ViewFrameReport.size).flatMap { $0.count == 2 ? $0 : nil } }
                s.settle { size() == [200, 60] }
                s.expect(size(), [200, 60], "across the column, as tall as it measures in the column's width")
                s.expect(widths.values.contains(200), true, "its measure handed the width it is laid out to")

                // A wider room, the same layout: one line.
                wide.wrappedValue = 400
                s.settle { size() == [400, 20] }
                s.expect(size(), [400, 20], "the room widened, it measures in the new width")
            },
            ConformanceCase("itsOwnSizeIsTheOneItMeasures", proves: [
                VerdictSubject(LayoutContract.self), VerdictSubject(LayoutContract.layout),
            ]) { s in
                let (above, below) = (Received<[Double]>(), Received<[Double]>())
                let height = State(wrappedValue: 30.0)
                s.start {
                    VStack {
                        Rectangle()
                            .fill(.blue)
                            .width(20)
                            .height(10)
                            .onEvent(ViewContract.layoutFrameChanged) { above.values.append($0) }
                        Layout([0], parameters: State(wrappedValue: 0.0).projectedValue) { _ in
                            Rectangle()
                                .fill(.red)
                                .width(40)
                                .height(height.projectedValue)
                        } placements: { context, _ in
                            context.subviews.map { view in
                                let size = view.sizeThatFits()
                                return Placement(Rect(x: 0, y: 0, width: size.width, height: size.height))
                            }
                        }
                        // As large as its tallest view.
                        .measure { context, _ in
                            let sizes = context.subviews.map { $0.sizeThatFits() }
                            return Size(
                                width: sizes.map(\.width).max() ?? 0, height: sizes.map(\.height).max() ?? 0)
                        }
                        Rectangle()
                            .fill(.green)
                            .width(20)
                            .height(10)
                            .onEvent(ViewContract.layoutFrameChanged) { below.values.append($0) }
                    }
                    .spacing(0)
                    .alignment(horizontal: .start, vertical: .top)
                }

                // How far below the first view the last stands: the first's height and the layout's own.
                let apart = {
                    guard let one = above.values.last.map(ViewFrameReport.inContent),
                          let two = below.values.last.map(ViewFrameReport.inContent)
                    else { return -1.0 }
                    return two[1] - one[1]
                }
                s.settle { apart() == 40 }
                s.expect(apart(), 40, "the view below under a layout as tall as its view measures")

                // Its view grown, the layout says another size and is measured again.
                height.wrappedValue = 50
                s.settle { apart() == 60 }
                s.expect(apart(), 60, "and under the taller layout once its view grew")
            },
            ConformanceCase("aRowTurnedColumnKeepsItsFieldsAndTheKeyboard", proves: [
                VerdictSubject(LayoutContract.self), VerdictSubject(LayoutContract.layout),
            ], needs: [
                VerdictSubject(FocusElementContract.focus, on: "TextField"), VerdictSubject(TextElementContract.text, on: "TextField"),
            ]) { s in
                let (name, city) = (State(wrappedValue: ""), State(wrappedValue: ""))
                let width = State(wrappedValue: 400.0)
                let rows = Received<Int>()
                s.start {
                    VStack {
                        // Placed by no parameters: the row turns a column by its room alone.
                        Layout([0, 1]) { index in
                            TextField(index == 0 ? name.projectedValue : city.projectedValue)
                                .width(150)
                                .id(index == 0 ? "name" : "city")
                        } placements: { context in
                            // Side by side while the fields' own widths fit the room, else one under the other.
                            let sizes = context.subviews.map { $0.sizeThatFits() }
                            let stacked = sizes.reduce(10) { $0 + $1.width } > context.bounds.width
                            rows.values.append(stacked ? 2 : 1)
                            var (across, down) = (0.0, 0.0)
                            return sizes.map { size in
                                defer { if stacked { down += size.height + 10 } else { across += size.width + 10 } }
                                return Placement(Rect(x: across, y: down, width: size.width, height: size.height))
                            }
                        }
                        .width(width.projectedValue).height(140)
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }
                let field = try s.element("name")
                let mounted = field.mount

                try s.settle {
                    do {
                        let frame = try s.place(of: field)
                        return frame.width > 0 && frame.height > 0
                    } catch is NotPlaced { return false }
                }
                guard s.failures == 0 else { return }
                try s.perform(.focus, on: field)
                try s.settle { try s.focused(field) }
                try s.perform(.type("Ada"), on: field)
                s.settle { name.wrappedValue == "Ada" && rows.values.last == 1 }
                s.expect(rows.values.last, 1, "side by side while the room holds both")

                width.wrappedValue = 200
                s.settle { rows.values.last == 2 }
                s.expect(rows.values.last, 2, "one under the other in the narrower room")
                let after = try s.element("name")
                s.expect(after.mount, mounted, "the same field, made once")
                s.expect(try s.focused(after), true, "which holds the keyboard still")
                s.expect(try s.held(TextElementContract.text, on: after), "Ada", "and the words typed in it")
            },
            ConformanceCase("mirroredRightToLeftItsViewsStandTurnedAboutItsMiddle", proves: [
                VerdictSubject(LayoutContract.mirrorsRightToLeft),
            ], needs: [VerdictSubject(VisualElementContract.layoutDirection, on: "Stack")]) { s in
                let (first, second) = (Received<[Double]>(), Received<[Double]>())
                s.start {
                    VStack {
                        Layout([0, 1], parameters: State(wrappedValue: 0.0).projectedValue) { index in
                            Rectangle()
                                .fill(index == 0 ? .red : .blue)
                                .onEvent(ViewContract.layoutFrameChanged) { (index == 0 ? first : second).values.append($0) }
                        } placements: { _, _ in
                            [Placement(Rect(x: 0, y: 0, width: 20, height: 10)), Placement(Rect(x: 30, y: 10, width: 20, height: 20))]
                        }
                        .mirrorsRightToLeft(true)
                        .width(60).height(40)
                    }
                    .alignment(horizontal: .start, vertical: .top)
                    .layoutDirection(.rightToLeft)
                }

                // Written 30 to the right of the first, the second stands 30 to its left: each turned about the middle.
                let apart = {
                    guard let one = first.values.last.map(ViewFrameReport.inContent),
                          let two = second.values.last.map(ViewFrameReport.inContent)
                    else { return [Double]() }
                    return [two[0] - one[0], two[1] - one[1]]
                }
                s.settle { apart() == [-30, 10] }
                s.expect(second.values.last.map(ViewFrameReport.size), [20, 20], "at the size its placement gives")
                s.expect(apart(), [-30, 10], "the second the mirror of where it is written from the first")
            },
            ConformanceCase("thePhaseTravelsWhereTheProgramSendsIt", proves: [
                VerdictSubject(LayoutContract.parameters),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let clock = DriverClock()
                let phase = State(wrappedValue: 0.0)
                let (handed, arrived) = (Received<Double>(), Received<MotionResult>())
                s.start(clock: clock) {
                    VStack {
                        Layout([0], parameters: phase.projectedValue) { _ in
                            Rectangle()
                                .fill(.red)
                        } placements: { _, phase in
                            handed.values.append(phase)
                            return [Placement(Rect(x: phase * 10, y: 0, width: 20, height: 20))]
                        }
                        .width(100).height(40)
                        Button("Go", policy: .ignoreWhileRunning) {
                            guard let channel = phase.projectedValue.motionChannel else { return }
                            arrived.values.append(try await channel.move(to: 4).result())
                        }
                        .id("go")
                    }
                    .alignment(horizontal: .start, vertical: .top)
                    .motionLaw(.eased(.milliseconds(400), curve: .linear), for: phase.projectedValue)
                }
                s.settle { handed.values.last == 0 }

                // The handler runs as the host runs a run's first steps; the clock waits for it.
                try s.perform(.activate, on: s.element("go"))
                s.settle { phase.wrappedValue == 4 }
                s.frames(of: clock, until: 200)
                let between = handed.values.last ?? 0
                s.expect(between > 0 && between < 4, true, "on its way half its time in, never at the destination at once")

                s.frames(of: clock, until: 1_000)
                s.settle { arrived.values == [.reached(.animated)] }
                s.expect(handed.values.last, 4, "where the program sent it")
                s.expect(arrived.values, [.reached(.animated)], "and a move of it awaited until it arrived")
            },
            ConformanceCase("aRunSentOnTellsItsRestOnceWhereItStands", proves: [
                VerdictSubject(LayoutContract.settled),
            ], needs: [
                VerdictSubject(LayoutContract.parameters),
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            ]) { s in
                let clock = DriverClock()
                let phase = State(wrappedValue: 0.0)
                let rested = Received<Double>()
                s.start(clock: clock) {
                    VStack {
                        Layout([0], parameters: phase.projectedValue) { _ in
                            Rectangle()
                                .fill(.red)
                        } placements: { _, phase in
                            [Placement(Rect(x: phase * 10, y: 0, width: 20, height: 20))]
                        }
                        .onSettled { rested.values.append($0) }
                        .width(100).height(40)
                        Button("Go") { phase.wrappedValue = 4 }
                            .id("go")
                    }
                    .alignment(horizontal: .start, vertical: .top)
                    .motionLaw(.eased(.milliseconds(200), curve: .linear), for: phase.projectedValue)
                }
                s.frames(of: clock, until: 64)
                s.turn()
                s.expect(rested.values, [], "laid out at rest, it tells nothing")

                try s.perform(.activate, on: s.element("go"))
                s.settle { phase.wrappedValue == 4 }
                s.frames(of: clock, until: clock.now + 96)
                s.turn()
                s.expect(rested.values, [], "on its way, no rest")

                s.frames(of: clock, until: clock.now + 600)
                s.settle { rested.values == [4] }
                s.frames(of: clock, until: clock.now + 200)
                s.turn()
                s.expect(rested.values, [4], "told once, where its parameters rest")
            },
            ConformanceCase("eachAxisOfThePhaseTravelsOnItsOwn", proves: [
                VerdictSubject(LayoutContract.parameters),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let clock = DriverClock()
                let phase = State(wrappedValue: Orbit())
                let (handed, arrived) = (Received<Orbit>(), Received<MotionResult>())
                s.start(clock: clock) {
                    VStack {
                        Layout([0], parameters: phase.projectedValue) { _ in
                            Rectangle()
                                .fill(.red)
                        } placements: { _, phase in
                            handed.values.append(phase)
                            return [Placement(Rect(x: phase.turn * 10, y: 0, width: 20 * phase.zoom, height: 20))]
                        }
                        .width(100).height(40)
                        Button("Turn", policy: .ignoreWhileRunning) {
                            guard let channel = phase.projectedValue.motionChannel else { return }
                            arrived.values.append(try await channel.move(to: Orbit(turn: 4)).result())
                        }
                        .id("turn")
                        Button("Zoom") { phase.wrappedValue.zoom = 2 }
                            .id("zoom")
                    }
                    .alignment(horizontal: .start, vertical: .top)
                    .motionLaw(.eased(.milliseconds(400), curve: .linear), for: phase.projectedValue)
                }
                s.settle { handed.values.last == Orbit() }

                try s.perform(.activate, on: s.element("turn"))
                s.settle { phase.wrappedValue.turn == 4 }
                s.frames(of: clock, until: 200)
                try s.perform(.activate, on: s.element("zoom"))
                s.settle { phase.wrappedValue.zoom == 2 }

                // The turn's 400 ms end, the zoom sent halfway through it still on its way.
                s.frames(of: clock, until: 432)
                s.settle { arrived.values == [.reached(.animated)] }
                s.expect(handed.values.last?.turn, 4, "the turn arrived when it was due, the zoom sent meanwhile")
                s.expect(handed.values.last.map { $0.zoom > 1 && $0.zoom < 2 }, true, "the zoom on its own way")
                s.expect(arrived.values, [.reached(.animated)], "and the turn's move awaited to its end")

                s.frames(of: clock, until: 1_000)
                s.expect(handed.values.last, Orbit(turn: 4, zoom: 2), "both where they were sent")
            },
            ConformanceCase("mirroredRightToLeftTheHandMovesTheRunTheOtherWay", proves: [
                VerdictSubject(LayoutContract.mirrorsRightToLeft),
            ], needs: [VerdictSubject(ViewContract.interaction, on: LayoutContract.self), VerdictSubject(VisualElementContract.layoutDirection, on: "Stack")]) { s in
                let (clock, phase) = (DriverClock(), State(wrappedValue: 0.0))
                let layout = try HandLayouts.hand(s, clock: clock, phase: phase, mirrored: true)

                // 140 points to the right is 1.4 targets on in the mirror: let go still, it rests on the nearest.
                try s.perform(.sweep(by: Point(x: 140, y: 0), velocity: .zero), on: layout)
                s.frames(of: clock, until: 1_600)

                s.expect(phase.wrappedValue, 1, "on, the hand going the mirror's way")
            },
            ConformanceCase("anAxisOfKeyframesAloneLeavesTheHandAlone", proves: [
                VerdictSubject(LayoutContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let arrangement = State(wrappedValue: 0.0)
                let (clock, handed) = (DriverClock(), Received<Double>())
                s.start(clock: clock) {
                    VStack {
                        Layout([0], parameters: arrangement.projectedValue) { _ in
                            Rectangle()
                                .fill(.red)
                        } placements: { _, at in
                            handed.values.append(at)
                            return [Placement(Rect(x: at * 60, y: 0, width: 20, height: 20))]
                        }
                        .axis(range: 0...1, keyframes: .every(1))
                        .width(100).height(40)
                        Button("Go") { arrangement.wrappedValue = 1 }
                            .id("go")
                    }
                    .alignment(horizontal: .start, vertical: .top)
                    .motionLaw(.eased(.milliseconds(200), curve: .linear), for: arrangement.projectedValue)
                }
                s.settle { handed.values.last == 0 }
                let layout = try s.element(ofType: .layout)

                // Declared with keyframes and no input: the hand passes it by, the program moves it.
                try s.perform(.sweep(by: Point(x: -140, y: 0), velocity: Point(x: -600, y: 0)), on: layout)
                s.frames(of: clock, until: 1_600)
                s.expect(arrangement.wrappedValue, 0, "no hand moves an axis of keyframes alone")

                try s.perform(.activate, on: s.element("go"))
                s.frames(of: clock, until: 3_200)
                s.settle { handed.values.last == 1 }
                s.expect(handed.values.last, 1, "the program moves it to its keyframe")
            },
            ConformanceCase("aLongPressTakesTheViewUnderItToTheHand", proves: [
                VerdictSubject(LayoutContract.itemDragUpdated),
            ], needs: [VerdictSubject(ViewContract.interaction, on: RectangleContract.self)]) { s in
                let (clock, phase, told) = (DriverClock(), State(wrappedValue: 0.0), Received<String>())
                let view = try itemLayout(s, clock: clock, phase: phase, drag: .drag(.all, begins: .longPress), told: told)

                // The middle view stands from 30 to 50 across and 10 to 30 down: a press at its middle held past
                // a long press is its, and the layout is told where the hand is in its own room.
                try s.perform(.pressDown(at: Point(x: 10, y: 10)), on: view)
                s.frames(of: clock, until: clock.now + 600)
                try s.perform(.drag(to: Point(x: 40, y: 20)), on: view)
                s.frames(of: clock, until: clock.now + 48)
                try s.perform(.lift(at: Point(x: 40, y: 20)), on: view)
                s.frames(of: clock, until: clock.now + 600)

                s.expect(told.values.first, "1 at 40,20", "the view under the press, where it went down")
                s.expect(told.values.last, "1 at 70,30", "and where the hand took it")
                s.expect(phase.wrappedValue, 0, "the run stands")
            },
            ConformanceCase("aFirstMoveAcrossTakesTheViewUnderThePress", proves: [
                VerdictSubject(LayoutContract.itemDragUpdated),
            ], needs: [VerdictSubject(ViewContract.interaction, on: RectangleContract.self)]) { s in
                let (clock, phase, told) = (DriverClock(), State(wrappedValue: 0.0), Received<String>())
                let view = try itemLayout(
                    s, clock: clock, phase: phase, drag: .drag(.vertical, begins: .directional), told: told)

                try s.perform(.pressDown(at: Point(x: 10, y: 5)), on: view)
                try s.perform(.drag(to: Point(x: 12, y: 25)), on: view)
                s.frames(of: clock, until: clock.now + 48)
                try s.perform(.lift(at: Point(x: 12, y: 25)), on: view)
                s.frames(of: clock, until: clock.now + 600)

                s.expect(told.values.first, "1 at 40,15", "the view under the press")
                s.expect(told.values.last, "1 at 40,35", "moved down with the hand, and no way across: its drag's way")
                s.expect(phase.wrappedValue, 0, "the run stands")
            },
            ConformanceCase("aViewLetGoFarEnoughIsDismissed", proves: [
                VerdictSubject(LayoutContract.itemDismissed),
            ], needs: [
                VerdictSubject(ViewContract.interaction, on: RectangleContract.self),
                VerdictSubject(LayoutContract.itemDragUpdated),
            ]) { s in
                let (clock, phase, told) = (DriverClock(), State(wrappedValue: 0.0), Received<String>())
                let view = try itemLayout(
                    s, clock: clock, phase: phase,
                    drag: .drag(.vertical, begins: .directional).dismissal(directions: .down, threshold: 10),
                    told: told, dismissing: true)

                try s.perform(.pressDown(at: Point(x: 10, y: 5)), on: view)
                try s.perform(.drag(to: Point(x: 10, y: 28)), on: view)
                s.frames(of: clock, until: clock.now + 48)
                try s.perform(.lift(at: Point(x: 10, y: 28)), on: view)
                s.frames(of: clock, until: clock.now + 1_000)
                s.settle { told.values.last == "1 dismissed" }

                s.expect(told.values.last, "1 dismissed", "flown out of the room, its item told")
            },
            ConformanceCase("aClickOnAViewOpensItsItem", proves: [VerdictSubject(LayoutContract.self)]) { s in
                let opened = openedLayout(s)
                s.settle { (try? s.element("layout"))?.children.count == 3 }

                try s.perform(.tap(count: 1), on: s.element("layout").children[1])
                s.settle { !opened.values.isEmpty }
                s.turn()
                s.expect(opened.values, [1], "one click opens the view's item")
            },
            ConformanceCase("aDoubleClickOnAViewOpensItsItemOnce", proves: [VerdictSubject(LayoutContract.self)],
                            needs: [VerdictSubject(ViewContract.takesOneTapPerRun, on: GridContract.self)]) { s in
                let opened = openedLayout(s)
                s.settle { (try? s.element("layout"))?.children.count == 3 }

                try s.perform(.tap(count: 2), on: s.element("layout").children[1])
                s.settle { !opened.values.isEmpty }
                s.turn()
                s.expect(opened.values, [1], "a double-click opens it once: its second click no more")
            },
            ConformanceCase("aViewWhosePressTheHandTookOpensNothing", proves: [VerdictSubject(LayoutContract.self)],
                            needs: [VerdictSubject(ViewContract.interaction, on: LayoutContract.self)]) { s in
                let (clock, phase, opened) = (DriverClock(), State(wrappedValue: 0.0), Received<Int>())
                s.start(clock: clock) {
                    VStack {
                        Layout([0, 1, 2], parameters: phase.projectedValue) { _ in Rectangle().fill(.red) } placements: { _, at in
                            (0..<3).map { Placement(Rect(x: (Double($0) - at) * 50 + 40, y: 10, width: 20, height: 20)) }
                        }
                        .interaction(
                            .value(phase.projectedValue, gesture: .translation(.horizontal, unit: .points(100))).reversed(true)
                                .range(0...2).snaps(.every(1)).release(.projected(.eased(.milliseconds(400)))))
                        .onItemActivated { opened.values.append($0) }
                        .width(100).height(40).id("layout")
                    }
                    .alignment(horizontal: .start, vertical: .top)
                    .motionLaw(.eased(.milliseconds(300), curve: .linear), for: phase.projectedValue)
                }
                s.frames(of: clock, until: 64)
                let layout = try s.element("layout")

                // The press goes down on the first view, the hand sweeps the layout and lets it go back, and the press
                // lets go where it went down: the hand took it.
                try s.perform(.pressDown(at: Point(x: 10, y: 10)), on: layout.children[0])
                try s.perform(.sweep(by: Point(x: -30, y: 0), velocity: .zero), on: layout)
                s.frames(of: clock, until: clock.now + 1_000)
                try s.perform(.lift(at: Point(x: 10, y: 10)), on: layout.children[0])
                s.frames(of: clock, until: clock.now + 600)
                s.turn()
                s.expect(opened.values, [], "the hand took the press: its view opens nothing")
            },
        ]
    }
}

/// A layout of three views in a row, each opening its item: what it opened, told to the list it returns.
@MainActor
private func openedLayout(_ s: CaseHarness) -> Received<Int> {
    let opened = Received<Int>()
    s.start(reducesMotion: true) {
        VStack {
            Layout([0, 1, 2]) { _ in Rectangle().fill(.red) } placements: { _ in
                (0..<3).map { Placement(Rect(x: Double($0) * 30, y: 10, width: 20, height: 20)) }
            }
            .onItemActivated { opened.values.append($0) }
            .width(100).height(40).id("layout")
        }
        .alignment(horizontal: .start, vertical: .top)
    }
    return opened
}

/// A layout of three views a hand moves across, each taken by itself as its own `drag` says - told to `told` with
/// where the hand is, and one thrown away told where `dismissing` - its run on `clock`: the
/// middle view's element, once the room is told.
@MainActor
private func itemLayout(
    _ s: CaseHarness, clock: DriverClock, phase: State<Double>, drag: Interaction, told: Received<String>,
    dismissing: Bool = false
) throws -> MountedElement {
    s.start(clock: clock) {
        VStack {
            let layout = Layout([0, 1, 2], parameters: phase.projectedValue) { index in
                Rectangle()
                    .fill(.red)
                    .interaction(drag)
                    .id("view\(index)")
            } placements: { _, at in
                (0..<3).map { Placement(Rect(x: (Double($0) - at) * 30, y: 10, width: 20, height: 20)) }
            }
            .interaction(
                .value(phase.projectedValue, gesture: .translation(.horizontal, unit: .points(100))).reversed(true).range(0...2).snaps(.every(1))
                    .release(.projected(.eased(.milliseconds(400)))))
            .onItemDragUpdated { told.values.append("\($0.id) at \(Int($0.at.x)),\(Int($0.at.y))") }
            if dismissing {
                layout.onItemDismissed { told.values.append("\($0) dismissed") }
                    .width(100).height(40)
            } else {
                layout.width(100).height(40)
            }
        }
        .alignment(horizontal: .start, vertical: .top)
        // The parameters travel under the law declared for them.
        .motionLaw(.eased(.milliseconds(200), curve: .linear), for: phase.projectedValue)
    }
    s.frames(of: clock, until: 64)
    return try s.element("view1")
}

/// A phase of two axes: how far a run is turned, and how large it stands.
private struct Orbit: LayoutParameters {
    var turn = 0.0
    var zoom = 1.0

    static var axes: [WritableKeyPath<Orbit, Double>] { [\.turn, \.zoom] }
}
