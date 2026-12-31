// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A member handed to an element whose contract does not take it - one of a contract it does not wear, or one its
/// contract leaves out of `members` - compiles, so the description says it once, by every road an author writes.
@MainActor
final class WearingTests: XCTestCase {
    func testAPropertyOfAContractTheElementDoesNotWearIsSaid() {
        _ = Beacon().setValue(RangeElementContract.value, 3)

        XCTAssertTrue(hasComplained("Test.Beacon was handed `RangeElement.value`, and Test.Beacon wears no RangeElement"))
    }

    func testAStateOfAContractTheElementDoesNotWearIsSaid() {
        _ = Beacon().setValue(
            RangeElementContract.maximum, on: State(wrappedValue: 1.0).projectedValue, as: .animated)

        XCTAssertTrue(hasComplained("Test.Beacon was handed `RangeElement.maximum`"))
    }

    func testAnEventOfAContractTheElementDoesNotWearIsSaid() {
        _ = Beacon().onEvent(ClickElementContract.clicked) {}

        XCTAssertTrue(hasComplained("Test.Beacon was handed `ClickElement.clicked`"))
    }

    func testAMemberLeftOutOfTheContractsMembersIsSaid() {
        _ = Beacon().setValue(BeaconContract.unlisted, 2)

        XCTAssertTrue(hasComplained("`Test.Beacon.unlisted` is not among Test.Beacon's members"))
    }

    func testATierProtocolTheContractDoesNotListIsSaid() {
        _ = Beacon().font(.size(12))

        XCTAssertTrue(hasComplained("Test.Beacon was handed `FontElement.fontSize`"))
    }

    func testWhatTheElementWearsIsSaidNothing() {
        _ = Beacon().setValue(BeaconContract.glow, 0.5).opacity(0.5).onEvent(BeaconContract.flashed) {}

        XCTAssertFalse(hasComplained("Test.Beacon was handed `Test.Beacon.glow`"))
        XCTAssertFalse(hasComplained("Test.Beacon was handed `View.opacity`"))
        XCTAssertFalse(hasComplained("Test.Beacon was handed `Test.Beacon.flashed`"))
    }

    func testOnlyDeclaredMembersReachTheHost() {
        let renderer = Renders()
        let node = Beacon().setValue(BeaconContract.glow, 0.5)
            .setValue(RangeElementContract.value, 3)
            .onEvent(ClickElementContract.clicked) {}.node
        let first = renderer.render(node)
        XCTAssertEqual(first.properties[BeaconContract.glow.token], .number(0.5))
        XCTAssertNil(first.properties[RangeElementContract.value.token], "A foreign property should not cross the contract")
        XCTAssertNil(first.events, "No undeclared event should reach the host")
        let patch = renderer.render(Beacon().setValue(BeaconContract.glow, 0.5).setValue(RangeElementContract.value, 4).node)
        XCTAssertNil(patch.properties[RangeElementContract.value.token], "A delta should honor the same contract")
    }

    func testAnUnlistedMemberOfTheRightOwnerIsRejected() {
        let patch = Renders().render(Beacon().setValue(BeaconContract.unlisted, 2).node)
        XCTAssertNil(patch.properties[BeaconContract.unlisted.token], "The member is missing from its own contract")
    }

    func testTheSameNameCannotChangeItsKindOrItsType() {
        let wrongType = ElementProperty<BeaconContract, String>("glow")
        let wrongKind = ElementEvent<BeaconContract, Void>("glow")
        let wrongPayload = ElementEvent<BeaconContract, String>("flashed")
        for _ in 0..<2 {
            let heard = WindowDiagnostics()
            let patch = heard.observing {
                Renders().render(Beacon().setValue(BeaconContract.glow, 0.5)
                    .setValue(wrongType, "wrong")
                    .onEvent(wrongKind) {}
                    .onEvent(wrongPayload) { _ in }.node)
            }
            XCTAssertEqual(patch.properties[BeaconContract.glow.token], .number(0.5))
            XCTAssertNil(patch.events)
            XCTAssertEqual(heard.complaints.map(\.code), Array(repeating: .undeclaredMember, count: 3))
        }
    }

    func testARefusedDeferredPropertyNeverReadsTheApplication() {
        var calls = 0
        let wrong = ElementProperty<BeaconContract, String>("glow")
        let node = Beacon().setValue(BeaconContract.glow, 0.5).setValue(wrong, whenDescribed: {
            calls += 1
            return "invalid"
        }).node
        let patch = Renders().render(node)
        XCTAssertEqual(calls, 0)
        XCTAssertEqual(patch.properties[BeaconContract.glow.token], .number(0.5))
    }

    func testARejectedBindingDoesNotSubscribeOrReplaceAValue() {
        let value = State(wrappedValue: 3.0)
        let node = Beacon().setValue(BeaconContract.glow, 0.5)
            .setValue(RangeElementContract.maximum, on: value.projectedValue, as: .animated).node
        XCTAssertTrue(node.driven.isEmpty)
        let patch = Renders().render(node)
        XCTAssertEqual(patch.properties[BeaconContract.glow.token], .number(0.5))
        XCTAssertNil(patch.properties[RangeElementContract.maximum.token])
        XCTAssertNil(value.projectedValue.motionChannel)
    }

    func testAControlStateCannotInjectAMemberTheElementDoesNotWear() {
        var node = Beacon().node
        node.controlStates = [DeclaredState(key: ControlStateRules.normal, setters: [
            RangeElementContract.maximum.token: .number(9), BeaconContract.glow.token: .number(0.5),
        ])]
        let patch = Renders().render(node)
        XCTAssertEqual(patch.properties[BeaconContract.glow.token], .number(0.5))
        XCTAssertNil(patch.properties[RangeElementContract.maximum.token])
    }

    func testAStyleIsCheckedAgainstTheElementWearingIt() {
        let sheet = StyleSheet {
            Style<Beacon>().setValue(BeaconContract.glow, 0.5).setValue(RangeElementContract.value, 9)
        }
        let renderer = Renders()
        let node = styled(Beacon().node, with: sheet)
        let patch = renderer.render(node)
        XCTAssertEqual(patch.properties[BeaconContract.glow.token], .number(0.5))
        XCTAssertNil(patch.properties[RangeElementContract.value.token])
    }

    func testAnActOfAContractTheElementDoesNotWearIsRefused() async throws {
        let renders = Renders()
        let beacon = Control<Beacon>()
        renders.render(stack([Beacon().control(beacon).node], id: "root"))
        _ = drainedActs()

        let called = Task.immediate { @MainActor in try await beacon.call(WebViewContract.goBack) }
        let queued = drainedActs()
        for id in queued.compactMap(\.completion) {
            ReplyBuffer.current = .finished([])
            _ = Renderer.shared.dispatch(id)
        }
        stateUIRunJobs()

        XCTAssertTrue(queued.isEmpty, "nothing was sent")
        do {
            try await called.value
            XCTFail("an act its control does not take must throw")
        } catch {
            XCTAssertEqual(error as? StateUIError, .notAnAct(act: "WebView.goBack", control: "Test.Beacon"))
        }
        withExtendedLifetime(renders) {}
    }

    func testAnInvalidSampleNeverSubscribesOrTakesItsTarget() {
        let heard = WindowDiagnostics()
        let wrong = State(wrappedValue: 4)
        let node = heard.observing {
            Beacon().samples(\.glow) { _ in }
                .samples(\.integerGlow) { _ in XCTFail("An invalid sample was delivered.") }
                .samples(\.integerGlow, into: wrong.projectedValue)
                .samples(\.otherTier) { _ in }
                .samples(\.missing) { _ in }
                .node
        }
        XCTAssertEqual(node.shownReadings.map(\.property), [BeaconContract.glow.token])
        XCTAssertEqual(heard.complaints.map(\.code), Array(repeating: .undeclaredMember, count: 4))
        XCTAssertEqual(wrong.wrappedValue, 4)
    }

    func testATestReadsWhetherAnElementWearsAContract() {
        _ = Beacon()

        XCTAssertEqual(WornMembers.element(BeaconContract.nodeType, wears: ViewContract.self), true)
        XCTAssertEqual(WornMembers.element(BeaconContract.nodeType, wears: SliderContract.self), false)
        XCTAssertNil(WornMembers.element("Test.NeverMade", wears: ViewContract.self))
    }
}

/// An element of an application's own: a view with a glow of its own.
private enum BeaconContract: ElementContract {
    static let nodeType: NodeType = "Test.Beacon"
    static let tiers: [any Tier.Type] = [ViewContract.self]

    static let glow = ElementProperty<Self, Double>("glow")
    static let flashed = ElementEvent<Self, Void>("flashed")
    static let unlisted = ElementProperty<Self, Double>("unlisted")

    static let members: [any ContractMember] = [glow, flashed]
}

/// The element's view, wearing a tier protocol its contract does not list.
private struct Beacon: ElementView, FontElement, StyleTarget {
    static var nodeType: NodeType { BeaconContract.nodeType }
    var node = Node(contract: BeaconContract.self)
}

private extension SampleKeys where Target == Beacon {
    var glow: SampleKey<Double> { SampleKey(BeaconContract.glow) }
    var integerGlow: SampleKey<Int> { SampleKey(ElementProperty<BeaconContract, Int>("glow")) }
    var otherTier: SampleKey<Double> { SampleKey(RangeElementContract.maximum) }
    var missing: SampleKey<Double> { SampleKey(BeaconContract.unlisted) }
}
