// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest

@_spi(Host) @testable import StateUI

/// What a host's animator says of a state's channel, a test playing the host: the lanes it reads off the board,
/// and the report it makes back.
@MainActor
enum HostAnimatorReport {
    /// The binding a host wears `state` by and the lanes it reads off the board for it - what the board wrote since
    /// read first, as a host reads it; nil for a state the host carries no channel of.
    static func standing(_ state: Int32) -> (attachment: HostStateAttachment, lanes: HostChannelLanes)? {
        guard let storage = Renderer.shared.storage(of: state), let kind = storage.door else { return nil }

        let attachment = HostStateAttachment(state: state, direction: .inOut, door: kind, laneKind: storage.laneKind)
        _ = Renderer.shared.board.dirty()
        return HostBoundary.value(for: attachment).flatMap(HostBoundary.channelLanes(from:)).map { (attachment, $0) }
    }

    /// `state` as the host's animator leaves a movement that ended: at its destination, standing still.
    static func land(_ state: Int32, file: StaticString = #filePath, line: UInt = #line) {
        guard let (binding, standing) = standing(state) else {
            return XCTFail("the host carries no channel of that state", file: file, line: line)
        }

        let landed = HostChannelLanes(
            value: standing.destination, destination: standing.destination,
            velocity: standing.velocity.map { _ in 0 }, law: standing.law, completion: standing.completion,
            stopped: standing.stopped)
        XCTAssertTrue(
            HostBoundary.report(landed, updating: [.value, .velocity], through: binding), "the landing refused",
            file: file, line: line)
    }
}

/// A host's reports as a test playing the host says them, naming who made each as a host would.
@MainActor
extension HostBoundary {
    /// A whole value the user set on a control.
    @discardableResult
    static func report(_ value: CarriedForm, through attachment: HostStateAttachment) -> Bool {
        report(value, through: attachment, origin: .user)
    }

    /// Where a channel stands on the frame at `time`: the user's where the report moves the destination - a thumb
    /// dragged - the animation's otherwise.
    @discardableResult
    static func report(
        _ lanes: HostChannelLanes, updating update: HostChannelLaneGroups, through attachment: HostStateAttachment,
        at time: Double = 0
    ) -> Bool {
        report(
            lanes, updating: update, through: attachment, at: time,
            origin: update.contains(.destination) ? .user : .animation)
    }
}
