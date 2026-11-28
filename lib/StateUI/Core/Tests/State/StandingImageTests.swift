// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Observation
import XCTest
@_spi(Host) @testable import StateUI

/// A state the host animates and also sets as it stands has two images side by side - its channel one and its
/// value's own: the value's is handed every destination by whatever road it comes, a report through it lands the
/// state, a model exchanged renews both, and a feed stands beside no channel image.
@MainActor
final class StandingImageTests: XCTestCase {
    private let maximum = RangeElementContract.maximum.token
    private let width = VisualElementContract.width.token

    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// What the value's own image of `state` holds, as the host is next handed it.
    private func standing(_ state: Binding<Double>) throws -> Double {
        let image = try XCTUnwrap(state.storage.standingImage, "no image stands beside the channel one")
        guard case .lanes(let lanes) = Renderer.shared.board.read(image, lanes: LaneCount.own) else {
            XCTFail("the value's image holds no lanes")
            return .nan
        }
        return lanes[0]
    }

    /// The patch of the view written with the key `id`.
    private func find(_ id: String, in patch: HostPatch) -> HostPatch? {
        if patch.id == .named(id) { return patch }

        return patch.children.lazy.compactMap { self.find(id, in: $0) }.first
    }

    /// The number of the state the view under `id` is tied to through `property`.
    private func tie(_ id: String, _ property: PropertyKey, in patch: HostPatch) throws -> Int32 {
        try XCTUnwrap(find(id, in: patch)?.driven?.attachments[property]?.state, "\(id) is tied to no state")
    }

    /// THE VALUE'S IMAGE STANDS BESIDE THE CHANNEL ONE IN EITHER ORDER, each with its own shape: one that stood
    /// first stays the value's, numbered or not, and one asked for after the channel one is made then, once.
    func testTheValuesImageStandsBesideTheChannelImageInEitherOrder() throws {
        let first = State(wrappedValue: 0.2)
        let plain = try XCTUnwrap(first.projectedValue.image)
        _ = first.number

        let image = try XCTUnwrap(first.projectedValue.storage.channelImage(), "animated beside the value's image")
        XCTAssertFalse(plain === image, "one image wore two shapes")
        XCTAssertTrue(first.projectedValue.image === plain, "the value's image is the one that stood")
        XCTAssertEqual(plain.published.count, 8, "the value's image was reshaped")
        XCTAssertEqual(image.channelWidth, 1)

        let second = State(wrappedValue: 0.2)
        let channelImage = try XCTUnwrap(second.projectedValue.storage.channelImage())
        XCTAssertNil(second.projectedValue.storage.standingImage, "one image until something sets it as it stands")

        let beside = try XCTUnwrap(second.projectedValue.image)
        XCTAssertFalse(beside === channelImage)
        XCTAssertTrue(second.projectedValue.image === beside, "asked again, the same one")
        XCTAssertEqual(try standing(second.projectedValue), 0.2)
    }

    /// EVERY ROAD A DESTINATION COMES BY REACHES THE VALUE'S IMAGE: a write that travels, a movement, a stop, a
    /// snap, the host's report of a thumb dragged, and a write that lands with nothing to walk it.
    func testEveryRoadOfADestinationReachesTheValuesImage() throws {
        let level = State(wrappedValue: 0.2)
        let binding = level.projectedValue
        let renders = Renders()
        let patch = renders.render(VStack {
            Slider(0.5).maximum(binding).id("limit")
            Rectangle().width(binding).id("bar")
        }.node)

        level.wrappedValue = 0.5
        XCTAssertEqual(try standing(binding), 0.5, "a write")
        XCTAssertEqual(binding.storage.channelLanes?.value, 0.2, "the bar has yet to travel")

        try XCTUnwrap(binding.motionChannel).move(to: 0.6)
        XCTAssertEqual(try standing(binding), 0.6, "a movement")

        let bar = try tie("bar", width, in: patch)
        moved(bar, to: [0.35], mask: 1)
        try XCTUnwrap(binding.motionChannel).stop()
        XCTAssertEqual(level.wrappedValue, 0.35)
        XCTAssertEqual(try standing(binding), 0.35, "a stop")

        binding.land(0.7)
        XCTAssertEqual(try standing(binding), 0.7, "a snap")

        // The host reads what was written before it reports: a lane written since its last read stands.
        _ = Renderer.shared.hostCycle(now: Renderer.shared.board.frameTime + 16, reducesMotion: false)
        dragged(bar, to: 0.8)
        XCTAssertEqual(level.wrappedValue, 0.8)
        XCTAssertEqual(try standing(binding), 0.8, "the host's report of the channel")

        _ = renders.render(VStack { Slider(0.5).maximum(binding).id("limit") }.node)
        level.wrappedValue = 0.9
        XCTAssertEqual(try standing(binding), 0.9, "a write that lands")
        XCTAssertEqual(binding.storage.channelLanes?.value, 0.9, "nothing animates it: it stands where it was sent")
    }

    /// A REPORT THROUGH THE VALUE'S IMAGE LANDS THE STATE - where it is, where it is going, standing still - and
    /// one the state refuses is put back.
    func testAReportThroughTheValuesImageLandsTheState() throws {
        let level = State(wrappedValue: 0.2)
        let binding = level.projectedValue
        let patch = Renders().render(VStack {
            Slider(0.5).setValue(RangeElementContract.maximum, on: binding, as: .twoWay).id("limit")
            Rectangle().width(binding).id("bar")
        }.node)
        let limit = try tie("limit", maximum, in: patch)
        try XCTUnwrap(binding.motionChannel).move(to: 0.9)

        moved(limit, to: 0.4)

        XCTAssertEqual(level.wrappedValue, 0.4)
        let lanes = try XCTUnwrap(binding.storage.channelLanes)
        XCTAssertEqual([lanes.value, lanes.destination] + lanes.velocity, [0.4, 0.4, 0], "landed, still")

        binding.storage.refuses = { $0 > 1 ? "A level goes no further than one." : nil }
        moved(limit, to: 2)
        XCTAssertEqual(level.wrappedValue, 0.4, "a value the state refuses was taken")
        XCTAssertEqual(try standing(binding), 0.4, "the control was left showing what the state refused")
    }

    /// A CONVERSION'S RESULT HAS ITS OWN PAIR: what its sources make of a write reaches its value's image.
    func testAConversionsResultFeedsItsValuesImage() throws {
        let model = Model()
        held = model
        Renderer.shared.setApplication(SpanApplication())
        _ = Renderer.shared.renderHost(baseline: 0)
        let span = try XCTUnwrap(model.span)
        XCTAssertEqual(try standing(span), 120)

        model.level = 0.5

        XCTAssertEqual(span.wrappedValue, 180)
        XCTAssertEqual(try standing(span), 180)
    }

    /// A MODEL EXCHANGED RENEWS BOTH IMAGES: until the host has read the state again, a report through either
    /// speaks of the model before and is refused - the new model's setter does not run.
    func testAModelExchangedRenewsBothImages() throws {
        let model = Model()
        held = model
        Renderer.shared.setApplication(DialApplication())
        _ = Renderer.shared.renderHost(baseline: 0)
        let storage = model.$dial.level.storage
        let beside = try XCTUnwrap(storage.standingImage)
        let number = try XCTUnwrap(beside.number)
        let attachment = HostStateAttachment(state: number, direction: .inOut, door: .plain, laneKind: .number, lane: nil)
        let second = Dial()

        model.dial = second

        XCTAssertTrue(beside.renewed, "the value's image still speaks for the model before")
        XCTAssertFalse(HostBoundary.report(.lanes([0.9]), through: attachment, origin: .user))
        XCTAssertEqual(second.sets, 0, "a report of the model before set the model that stands")
    }

    /// A FEED STANDS BESIDE NO CHANNEL IMAGE, whichever came first: the host writes a feed, and nothing animates it.
    func testAFeedStandsBesideNoChannelImage() throws {
        let measured = CaliperContract.measured.token
        let fed = State(wrappedValue: Rect.zero)
        _ = Renders().render(VStack { Caliper().measured(into: fed.projectedValue).id("fed") }.node)

        XCTAssertNil(fed.projectedValue.storage.channelImage(), "a feed was animated")
        XCTAssertNil(fed.projectedValue.storage.standingImage)

        let animated = State(wrappedValue: Rect.zero)
        _ = animated.projectedValue.storage.channelImage()
        let patch = Renders().render(VStack { Caliper().measured(into: animated.projectedValue).id("fed") }.node)

        XCTAssertNil(find("fed", in: patch)?.driven?.attachments[measured], "an animated state was fed")
        XCTAssertNil(
            animated.projectedValue.storage.standingImage, "the refused feed stood an image beside the channel one")

        // And by the token's road, which knows the value only as one the host can carry.
        let tokened = fedByToken(animated.projectedValue, through: measured)
        let byToken = Renders().render(VStack { tokened.id("token") }.node)
        XCTAssertNil(
            find("token", in: byToken)?.driven?.attachments[measured], "an animated state was fed by its token")
        XCTAssertNil(animated.projectedValue.storage.standingImage)
    }

    /// A rectangle fed `state` through `property`, by the road that knows the value only as one a host carries.
    private func fedByToken<Value: LaneValue>(
        _ state: Binding<Value>, through property: PropertyKey
    ) -> Rectangle.Modified {
        Rectangle().setValue(property, on: state, direction: .in, door: .feed)
    }
}

/// A model of the kind another package ships, which counts what its level is set to.
@MainActor @Observable
private final class Dial {
    private var kept = 0.2
    @ObservationIgnored var sets = 0

    var level: Double {
        get { kept }
        set {
            sets += 1
            kept = newValue
        }
    }
}

/// What the pages under test show.
@MainActor
private final class Model {
    @State var level = 0.2
    @State var dial = Dial()

    /// The conversion's result the page shows, as the page made it.
    var span: Binding<Double>?
}

@MainActor private var held = Model()

private struct SpanApplication: Application {
    var body: some Scene { WindowGroup { SpanPage() } }
}

private struct SpanPage: View {
    var body: some View {
        let span = held.$level.convert { 80 + 200 * $0 }
        let _ = held.span = span

        VStack {
            Slider(0.5).maximum(span)
            Rectangle().width(span)
        }
    }
}

private struct DialApplication: Application {
    var body: some Scene {
        WindowGroup {
            VStack {
                Slider(0.5).setValue(RangeElementContract.maximum, on: held.$dial.level, as: .twoWay)
                Rectangle().width(held.$dial.level)
            }
        }
    }
}
