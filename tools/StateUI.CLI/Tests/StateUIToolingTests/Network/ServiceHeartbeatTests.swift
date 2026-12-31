// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

final class ServiceHeartbeatTests: XCTestCase {
    func testProgressKeepsAQuietOperationAlive() {
        let clock = ServiceHeartbeat(interval: .seconds(1))
        let start = ContinuousClock.now
        clock.received(at: start)
        clock.opened()
        XCTAssertEqual(clock.step(at: start + .seconds(1)), .ask)
        XCTAssertEqual(clock.step(at: start + .seconds(2)), .wait)
        clock.received(at: start + .seconds(3))
        XCTAssertEqual(clock.step(at: start + .seconds(4)), .ask)
        XCTAssertFalse(clock.lost)
        XCTAssertEqual(clock.step(at: start + .seconds(7)), .close)
        XCTAssertTrue(clock.lost)
    }

    func testAQuietCallEndsOnlyWhenTheServiceStopsAnswering() async throws {
        for (responds, operation) in [(true, false), (false, false), (false, true)] {
            let listener = try StreamSocket.listen(on: "127.0.0.1", port: 0)
            defer { listener.close() }
            var guest = ServedTool(address: "127.0.0.1", port: listener.port, workspaceUri: "file:///")
            guest.heartbeatInterval = .milliseconds(150)
            let asked = Task { [guest] in
                try await ServiceProbe.within(.seconds(8)) {
                    if operation {
                        return try await guest.operation("build", .object([:]), reporter: BuildReporter())
                    }
                    return try await guest.query("server/info", .object([:]))
                }
            }
            let peer = try await Task.detached { try listener.accept() }.value
            defer { peer.close() }
            let serving = Task.detached {
                let writer = SocketWriter(peer)
                let connection = Connection(
                    server: ToolingService.identity, apiVersions: Release.apiVersions, methods: ToolingService().methods,
                    send: writer.write, diagnose: { _ in }, backlog: writer.backlog)
                var reader = FrameReader()
                var held: Data?
                var probes = 0
                loop: for await bytes in peer.chunks() {
                    for body in try reader.take(bytes) {
                        let frame = Data("Content-Length: \(body.count)\r\n\r\n".utf8) + body
                        let fields = try JSONSerialization.jsonObject(with: body) as? [String: Any]
                        if fields?["method"] as? String == "build", let id = fields?["id"] as? String {
                            let handle = OperationHandle(operationId: "silent", state: .running)
                            writer.write(try Frame.encode(.response(
                                id: .string(id), outcome: .result(JSONValue(encoding: handle)))))
                            continue
                        }
                        if fields?["method"] as? String == "server/info" {
                            if fields?["id"] as? String != "heartbeat" {
                                held = frame
                                continue
                            }
                            probes += 1
                            if !responds { continue }
                        }
                        if !(await connection.receive(frame)) { break loop }
                        if probes >= 5, let request = held {
                            held = nil
                            _ = await connection.receive(request)
                        }
                    }
                }
                await connection.end()
                return probes
            }
            do {
                let answer = try await asked.value
                XCTAssertTrue(responds)
                XCTAssertEqual(try answer.decode(ServerInfo.self).server.name, "stateui")
            } catch let error as ToolingError {
                XCTAssertFalse(responds, error.message)
                XCTAssertTrue(error.message.contains("stopped responding"), error.message)
            }
            peer.close()
            let probes = try await serving.value
            XCTAssertGreaterThanOrEqual(probes, responds ? 5 : 1)
        }
    }

    func testASilentGuestIsNamedWithoutReceivingFIN() async throws {
        let listener = try StreamSocket.listen(on: "127.0.0.1", port: 0)
        defer { listener.close() }
        let machine = RemoteMachine(name: "Quiet", address: "127.0.0.1", port: listener.port,
                                    client: "test", token: "test", service: "Test")
        var guest = ServedTool(remote: machine, workspaceUri: "file:///")
        guest.heartbeatInterval = .milliseconds(50)
        let asked = Task { [guest] in
            try await ServiceProbe.within(.seconds(4)) {
                try await guest.opening()
            }
        }
        let peer = try await Task.detached { try listener.accept() }.value
        defer { peer.close() }
        do {
            _ = try await asked.value
            XCTFail("the guest answered nothing")
        } catch let error as ToolingError {
            XCTAssertEqual(error.code, .toolFailed)
            XCTAssertTrue(error.message.contains("Quiet stopped responding"), error.message)
        }
    }
}
