// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

final class HostDevicesTests: XCTestCase {
    private let takes: (HostFamily, String) -> Bool = { host, device in
        switch host {
        case .uikit: ["iPhone 18 Pro", "C899", "Shared"].contains(device)
        case .android: ["emulator-5554", "190a991d", "Shared"].contains(device)
        default: false
        }
    }

    /// EACH DEVICE GOES TO THE ONE HOST THAT TAKES IT, in whatever order they are named; a host named no device
    /// keeps its own choice.
    func testEachDeviceGoesToTheOneHostThatTakesIt() throws {
        let hosts: [HostFamily] = [.appkit, .uikit, .android, .web]
        XCTAssertEqual(try HostDevices.assigned(["emulator-5554", "iPhone 18 Pro"], to: hosts, takes: takes),
                       [.uikit: "iPhone 18 Pro", .android: "emulator-5554"])
        XCTAssertEqual(try HostDevices.assigned(["190a991d"], to: hosts, takes: takes), [.android: "190a991d"])
        XCTAssertEqual(try HostDevices.assigned([], to: hosts, takes: takes), [:])
    }

    /// A DEVICE THAT IS NOT ONE HOST'S IS REFUSED: one no host named takes, one two take, and a second of one host.
    func testADeviceThatIsNotOneHostsIsRefused() {
        let hosts: [HostFamily] = [.appkit, .uikit, .android]
        for (devices, word) in [(["Pixel 9"], "No host of appkit, uikit, android takes Pixel 9"), (["Shared"], "uikit and android"),
                                (["C899", "iPhone 18 Pro"], "one device")] {
            XCTAssertThrowsError(try HostDevices.assigned(devices, to: hosts, takes: takes), devices.joined()) { error in
                XCTAssertEqual((error as? ToolingError)?.code, .invalidConfiguration)
                XCTAssertTrue((error as? ToolingError)?.message.contains(word) == true, "\(error)")
            }
        }
        XCTAssertThrowsError(try HostDevices.assigned(["iPhone 18 Pro"], to: [.appkit, .web], takes: takes), "no host of the round takes one")
    }

    /// A MACHINE WORKS ONE HOST OF A ROUND: one that two hosts worked elsewhere take is refused in a machine's words,
    /// and so is a second machine of one host; a machine and a device named together go each to its host.
    func testAMachineWorksOneHostOfARound() throws {
        let works: (HostFamily, String) -> Bool = { host, device in
            switch host {
            case .gtk: ["Ubuntu", "Fedora"].contains(device)
            case .web: device == "Ubuntu"
            default: self.takes(host, device)
            }
        }
        for (devices, hosts, word) in [(["Ubuntu"], [HostFamily.appkit, .gtk, .web], "a machine runs one host's families at a time"),
                                       (["Ubuntu", "Fedora"], [.appkit, .gtk], "one machine")] {
            XCTAssertThrowsError(try HostDevices.assigned(devices, to: hosts, machines: [.gtk, .web], takes: works), devices.joined()) { error in
                XCTAssertTrue((error as? ToolingError)?.message.contains(word) == true, "\(error)")
            }
        }
        XCTAssertEqual(try HostDevices.assigned(["Ubuntu", "emulator-5554"], to: [.android, .gtk], machines: [.gtk], takes: works),
                       [.android: "emulator-5554", .gtk: "Ubuntu"])
    }

    /// A HOST NAMED ALONE TAKES THE DEVICE NAMED, its or not - the machine its families run on is one - and refuses
    /// it in its own words; two are still refused.
    func testAHostNamedAloneTakesTheDeviceNamed() throws {
        XCTAssertEqual(try HostDevices.assigned(["Ubuntu"], to: [.gtk], takes: takes), [.gtk: "Ubuntu"])
        XCTAssertEqual(try HostDevices.assigned(["Pixel 9"], to: [.uikit], takes: takes), [.uikit: "Pixel 9"])
        XCTAssertThrowsError(try HostDevices.assigned(["Ubuntu", "Windows 11"], to: [.gtk], takes: takes))
    }
}
