// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A report a refusal takes back publishes nothing of what it took back: the host's run of a source it wrote and put
/// back travels on to its own deadline, its waiter answered as it arrives.
@MainActor
final class RefusedReportTests: XCTestCase {
    func testARefusedReportLeavesTheHostsRunOnItsWay() throws {
        let openScene = OpenScene(id: "refused", declaration: 0)
        let kind = InternedName("refused.document")
        openScene.open(kind, value: AnyHashable(1.0), text: "1")
        openScene.open(kind, value: AnyHashable(2.0), text: "2")
        let (a, b) = (openScene.windowValue(openScene.windows[0], as: Double.self),
            openScene.windowValue(openScene.windows[1], as: Double.self))
        let sum = Binding<Double>.multi(a.projectedValue, b.projectedValue).convert({ $0 + $1 }, back: { _ in (3, 3) })
        let back = try XCTUnwrap(sum.storage.conversion)
        let differ = Differ()
        let mounted = differ.reconcile(nil, with: VStack {
            Slider(a.projectedValue).maximum(100)
            Slider(b.projectedValue).maximum(100)
            Slider(sum).maximum(100)
        }.node).node
        let board = Renderer.shared.board
        board.cycle(now: 0, reducesMotion: false)
        _ = board.dirty()
        a.projectedValue.land(0)
        let arrival = try XCTUnwrap(a.projectedValue.motionChannel).move(to: 1, .eased(.seconds(1), curve: .linear))
        board.cycle(now: 0, reducesMotion: false)
        _ = board.dirty()
        let image = try XCTUnwrap(a.storage.channelImage())
        let attachment = HostStateAttachment(state: try XCTUnwrap(image.number), direction: .inOut, door: .animated, laneKind: .number)
        let animator = Animator()
        let channels = StateChannels(animator: animator)
        channels.attach(attachment.state)
        let initial = try XCTUnwrap(Renderer.shared.hostValue(for: attachment))
        _ = channels.presentedValue(for: attachment, from: initial, now: 0, reducesMotion: false)
        _ = (channels.takeOutputs(), channels.takeCompletions())
        // A tenth of the way, the host reports where the value stands.
        channels.follow(animator.advance(to: 100))
        for output in channels.takeOutputs() {
            if let report = output.reported { _ = Renderer.shared.hostReported(output.standing, updating: report, through: attachment, at: 100, origin: output.origin) }
        }
        board.cycle(now: 100, reducesMotion: false)
        _ = board.dirty()

        guard case .refused = back.writeBack(6.0, origin: .user) else {
            return XCTFail("the report refused: two windows of a kind asked for one value")
        }
        board.cycle(now: 100, reducesMotion: false)
        for change in board.dirty() where change.number == attachment.state {
            let carried = ImageBytes.carried(of: change.bytes, lanes: LaneCount.own)
            channels.receive(HostStateChange(state: change.number, changed: change.mask, value: carried), now: 100, reducesMotion: false)
        }
        XCTAssertEqual(channels.takeCompletions().count, 0, "no run cut short")

        channels.follow(animator.advance(to: 1_000))
        XCTAssertEqual(try XCTUnwrap(channels.takeOutputs().last?.standing.value.first), 1, accuracy: 1e-9, "at its own deadline")
        XCTAssertEqual(channels.takeCompletions().map(\.result), [.animated], "its waiter answered as it arrived")
        withExtendedLifetime((openScene, mounted, differ, back, arrival)) {}
    }
}
