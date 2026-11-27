// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
import Glibc
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import StateUIConformance
import XCTest

/// A page and its counter: a click raises the count, and the caption reads it.
struct CounterPage: View {
    @State private var count = 0

    var body: some View {
        VStack {
            Text("count \(count)")
            Button("Add")
                .onClicked { count += 1 }
        }
    }
}

@MainActor
final class GTKRendererTests: XCTestCase {
    /// The display cycle ticks with a window GTK draws: a window hidden by its scene stops its frames, and another
    /// scene's window in front gives them (`ApplicationLifecycle.framesWindow`).
    func testTheFramesComeFromAWindowTheScreenShows() throws {
        try onUIThread {
            let host = GTKRenderer.running(application: { TwoScenesApplication() })
            try XCTUnwrap(host.views(GTKButtonView.self).first).click()
            host.settle { host.windows.count == 2 }
            let (first, second) = (host.windows[0], host.windows[1])

            // As GTK tells it, settled at once: no event of the desktop's between the telling and the reading.
            for (window, active) in [(first, true), (second, false), (first, false), (second, true)] {
                host.runtime.windowStateChanged(try XCTUnwrap(window.element), minimized: false, activated: active)
                host.runtime.settlePhases()
            }
            XCTAssertTrue(first.window.isHidden, "the first scene's window hidden by its scene")
            XCTAssertTrue(host.frameClock.widget == second.window.widget, "the frames of the window in front")

            host.runtime.windowStateChanged(try XCTUnwrap(first.element), minimized: false, activated: true)
            host.runtime.windowStateChanged(try XCTUnwrap(second.element), minimized: true, activated: false)
            host.runtime.settlePhases()
            XCTAssertTrue(host.frameClock.widget == first.window.widget, "the second minimized: the first's")

            let clock = try XCTUnwrap(gtk_widget_get_frame_clock(second.window.widget))
            GTKWindow.reportLaidOut(clock, window: second.window.number)
            XCTAssertNotNil(GTKWindow.reportedFrame(of: second.window.number))
            second.window.close()
            XCTAssertNil(GTKWindow.reportedFrame(of: second.window.number), "a window gone keeps no frame of its readers")
        }
    }

    /// The accent the user chooses is heard where libadwaita offers one to choose: the style manager telling it
    /// changed tells the environment's watcher, as the theme turning does.
    func testAnAccentChangeIsHeard() throws {
        try onUIThread {
            let style = adw_style_manager_get_default()!
            try XCTSkipUnless(GTKEnvironment.offersAccent, "this libadwaita offers no accent to choose")
            let heard = Received<Int>()
            GTKEnvironment.watch { heard.values.append(1) }
            g_object_notify(UnsafeMutableRawPointer(style).assumingMemoryBound(to: GObject.self), "accent-color")
            XCTAssertEqual(heard.values.count, 1, "nobody heard the accent change")
        }
    }

    /// The accent read is the one drawn now: an accent the application gives is read at once, and libadwaita's own
    /// again once taken away - however many times it was read before.
    func testTheAccentReadIsTheOneDrawnNow() throws {
        try onUIThread {
            _ = GTKRenderer.running { Text("Accent") }
            try XCTSkipUnless(GTKEnvironment.offersAccent, "this libadwaita takes no accent of the application's")
            let own = GTKEnvironment.accent
            let brick = try XCTUnwrap(GTKBrush.rgba(Color.firebrick.memberValue))
            GTKStyleSheet.accent(brick, variables: true)
            defer { GTKStyleSheet.accent(nil, variables: true) }
            XCTAssertEqual(GTKEnvironment.accent, .firebrick, "the application's")

            GTKStyleSheet.accent(nil, variables: true)
            XCTAssertEqual(GTKEnvironment.accent, own, "libadwaita's own again")
        }
    }

    /// A page's controls are GTK's, shown in a window: the words it describes are the words GTK holds.
    func testThePageShowsItsControlsInAWindow() {
        onUIThread {
            let host = GTKRenderer.running { CounterPage() }

            XCTAssertEqual(host.views(GTKTextView.self).map(\.text), ["count 0"])
            XCTAssertEqual(host.views(GTKButtonView.self).map(\.text), ["Add"])
            XCTAssertNotNil(host.window?.content, "the window shows no page")
            XCTAssertEqual(gtk_widget_get_mapped(host.views(GTKButtonView.self)[0].widget), 1, "the button is not on screen")
        }
    }

    /// The proof of the host's spine: the click reaches the handler, the state it wrote renders, and the patch
    /// reaches GTK.
    func testAClickRendersWhatItsHandlerChanged() throws {
        try onUIThread {
            let host = GTKRenderer.running { CounterPage() }
            let button = try XCTUnwrap(host.views(GTKButtonView.self).first)

            button.click()
            button.click()

            XCTAssertEqual(host.views(GTKTextView.self).map(\.text), ["count 2"])
        }
    }

    func testAControlNoRegistrationAnswersShowsItsName() {
        onUIThread {
            let host = GTKRenderer.running { VStack { Map() } }

            XCTAssertEqual(host.views(GTKUnsupportedView.self).map(\.text), ["GTK: unsupported Map"])
        }
    }

    /// The window opens at the size its element says, and the user may make it no smaller than it says.
    func testTheWindowTakesTheSizeItsElementSays() throws {
        try onUIThread {
            let host = GTKRenderer.running { SizedPage() }
            let window = try XCTUnwrap(host.window).widget
            var size: (Int32, Int32) = (0, 0)
            gtk_window_get_default_size(window.of(GtkWindow.self), &size.0, &size.1)
            XCTAssertEqual(size.0, 700)
            XCTAssertEqual(size.1, 500)
            var least: (Int32, Int32) = (0, 0)
            gtk_widget_get_size_request(window, &least.0, &least.1)
            XCTAssertEqual(least.0, 400)
            XCTAssertEqual(least.1, 294, "GNOME's smallest where the element says none")
        }
    }

    /// The desktop's style, dark or light, is the application's theme.
    func testTheDesktopsStyleIsTheApplicationsTheme() {
        onUIThread {
            _ = GTKRenderer.running { Text("styled") }
            let dark = adw_style_manager_get_dark(adw_style_manager_get_default()) != 0

            XCTAssertEqual(StandardEnvironment.application.info.colorScheme, dark ? .dark : .light)
        }
    }

    /// The window is titled as the window element says.
    func testTheWindowWearsItsTitle() throws {
        try onUIThread {
            let host = GTKRenderer.running { CounterPage() }
            host.window?.setTitle("Counter")

            let window = try XCTUnwrap(host.window)
            XCTAssertEqual(String(cString: gtk_window_get_title(window.widget.of(GtkWindow.self))), "Counter")
        }
    }
}

/// A page that sizes its window as it is made.
private struct SizedPage: View {
    @Environment(\.window) private var window

    var body: some View {
        let window = self.window
        return Text("sized").onCreated {
            window.width = 700
            window.height = 500
            window.minimumWidth = 400
        }
    }
}

extension GTKRendererTests {
    /// A window the tree closes tells nothing: GTK says it went, and that is the tree's own closing.
    func testAWindowTheTreeClosesTellsNothing() throws {
        try onUIThread {
            let host = GTKRenderer.running { PhasePage() }
            let window = try XCTUnwrap(host.window)
            host.settle { host.views(GTKTextView.self).first?.text.hasSuffix("activated") == true }
            let before = host.views(GTKTextView.self).map(\.text)

            window.close()
            for _ in 0..<10 { host.step() }

            XCTAssertEqual(host.views(GTKTextView.self).map(\.text), before, "no phase, no going")
        }
    }

    /// A window the user closes - its close button, Alt+F4 - hears it is going.
    func testAWindowTheUserClosesIsHeard() throws {
        try onUIThread {
            let gone = Received<String>()
            let host = GTKRenderer.running(application: { GoingApplication(gone: gone) })
            let window = try XCTUnwrap(host.window)

            gtk_window_close(window.widget.of(GtkWindow.self))
            host.settle { gone.values.contains("window") }

            XCTAssertEqual(gone.values, ["window"])
        }
    }

}

extension GTKRendererTests {
    /// A window's surface tells every change of its state, its tiling and its focus among them: the window says it
    /// is active or minimized again only where that changed, so a notice of something else unsays nothing.
    func testAWindowTellsItsStateOnlyWhereItChanged() throws {
        try onUIThread {
            let host = GTKRenderer.running { ScenePhaseLabel() }
            let phase = { host.views(GTKTextView.self).last?.text }
            let controller = try XCTUnwrap(host.windows.first)
            let element = try XCTUnwrap(controller.element)
            // The window's own activation comes as the desktop gives it: waited for, then told as it stands.
            host.settle { false }
            host.windowStateChanged(number: controller.window.number)

            host.runtime.windowStateChanged(element, minimized: false, activated: false)
            host.settle { phase() == "\(SessionPhase.inactive)" }
            host.windowStateChanged(number: controller.window.number)
            host.settle { false }

            XCTAssertEqual(phase(), "\(SessionPhase.inactive)")
        }
    }

    /// The user's languages are the locale names GLib reads, most wanted first, each as a tag said once - without
    /// its codeset and modifier, the C locale no language - and the core holds them so, the first the locale's own.
    func testTheUsersLanguagesAreGLibsNamesAsTags() {
        XCTAssertEqual(
            GTKEnvironment.languages(of: ["pl_PL.UTF-8", "pl_PL", "pl", "en_US@latin", "en_US.UTF-8", "C"]),
            ["pl-PL", "pl", "en-US"])
        XCTAssertEqual(GTKEnvironment.languages(of: ["C", "POSIX"]), [])
        onUIThread {
            _ = GTKRenderer.running { Text("Languages") }
            let locale = StandardEnvironment.locale
            let first = g_get_language_names()?.pointee.map { String(cString: $0) } ?? "C"
            if GTKEnvironment.languages(of: [first]).isEmpty {
                XCTAssertEqual(locale.languages, [], "the C locale is no language")
            } else {
                XCTAssertEqual(locale.languages.first, locale.language, "the first is the locale's own")
            }
        }
    }

    /// The page reads the machine the desktop describes: the locale GLib and the C library have, the power UPower
    /// has - none on a machine with no battery - and the network GIO has; none is left unknown.
    func testThePageReadsTheMachinesLocalePowerAndNetwork() throws {
        try onUIThread {
            let host = GTKRenderer.running { MachinePage() }
            let said = try XCTUnwrap(host.views(GTKTextView.self).first?.text).split(separator: " ").map(String.init)
            let language = g_get_language_names()?.pointee.map { String(cString: $0) } ?? ""

            XCTAssertEqual(said.count, 4, said.joined(separator: " "))
            guard said.count == 4 else { return }
            XCTAssertTrue(language.hasPrefix(said[0].replacingOccurrences(of: "-", with: "_")) || language == "C", said[0])
            XCTAssertFalse(said[1].isEmpty, "a time zone")
            XCTAssertNotEqual(said[2], "\(BatteryState.unknown)", "the power")
            XCTAssertNotEqual(said[3], "\(NetworkAccess.unknown)", "the network")
        }
    }

    /// A zone the machine changed while the application stood behind - which the desktop tells no change of - is read
    /// again as it comes back to the front.
    func testAZoneChangedMeanwhileIsReadAgainAtTheFront() {
        onUIThread {
            let was = getenv("TZ").map { String(cString: $0) }
            defer { if let was { setenv("TZ", was, 1) } else { unsetenv("TZ") } }
            setenv("TZ", "Europe/Warsaw", 1)
            let host = GTKRenderer.running { Text("Zone") }
            XCTAssertEqual(StandardEnvironment.locale.timeZone, "Europe/Warsaw")

            setenv("TZ", "Asia/Tokyo", 1)
            host.readEnvironmentAgain()
            XCTAssertEqual(StandardEnvironment.locale.timeZone, "Asia/Tokyo")
        }
    }

    /// The accessibility settings reported are the desktop's: its animations, libadwaita's contrast, GNOME's screen
    /// reader and the text scale, as GTK reads them for its own drawing.
    func testThePageReadsTheDesktopsAccessibilitySettings() {
        onUIThread {
            HostBoundary.setAccessibilityInfo(HostAccessibilityInfo(
                reducesMotion: !GTKEnvironment.reducesMotion, prefersHigherContrast: true,
                isScreenReaderOn: !GTKEnvironment.isScreenReaderOn, textScale: 0))
            _ = GTKRenderer.running { Text("Settings") }
            let settings = StandardEnvironment.device.accessibility

            XCTAssertEqual(settings.reducesMotion, GTKEnvironment.reducesMotion)
            XCTAssertEqual(
                settings.prefersHigherContrast, adw_style_manager_get_high_contrast(adw_style_manager_get_default()) != 0)
            XCTAssertEqual(settings.isScreenReaderOn, GTKEnvironment.isScreenReaderOn)
            XCTAssertEqual(settings.textScale, GTKEnvironment.textScale)
        }
    }
}

/// A page saying the locale's tag and zone, the battery's state and the network's access.
private struct MachinePage: View {
    @Environment(\.locale) private var locale
    @Environment(\.device) private var device

    var body: some View {
        Text("\(locale.language?.identifier ?? "") \(locale.timeZone?.identifier ?? "") \(device.battery.state) \(device.connectivity.networkAccess)")
    }
}

/// A page saying the application's phase and its window's.
private struct PhasePage: View {
    @Environment(\.application) private var application
    @Environment(\.window) private var window

    var body: some View {
        Text("\(application.phase) \(window.phase)")
    }
}

/// An application whose window says when it is going.
private struct GoingApplication: Application {
    var gone = Received<String>()

    var body: some Scene { GoingScene(gone: gone) }
}

private struct GoingScene: Scene {
    let gone: Received<String>

    var body: some Scene {
        let gone = self.gone

        WindowGroup { GoingPage(gone: gone) }
    }
}

/// A page hearing its window go.
private struct GoingPage: View {
    let gone: Received<String>
    @Environment(\.window) private var window

    var body: some View {
        let gone = self.gone
        let window = self.window
        return Text("going")
            .onChanged(window.phase) { if window.phase == .background { gone.values.append("window") } }
    }
}

/// A label reading its scene's phase, each phase it reads written down.
private struct ScenePhaseLabel: View {
    @Environment(\.scene) private var scene

    var body: some View {
        Text("\(scene.phase)")
    }
}

/// An application of two scenes: the first's window, hidden while the other is in front, opens the second's.
private struct TwoScenesApplication: Application {
    var body: some Scene {
        FirstScene()
        SecondScene()
    }
}

private struct FirstScene: Scene {
    var body: some Scene {
        WindowGroup { OpeningSecondPage() }.hidesWhenInactive(true)
    }
}

private struct SecondScene: Scene {
    var body: some Scene {
        Window(WindowKind("frames.second")) { Text("Second") }
    }
}

private struct OpeningSecondPage: View {
    @Environment(\.application) private var application

    var body: some View {
        let application = self.application
        return Button("Open").onClicked(policy: .ignoreWhileRunning) { try await application.openWindow(WindowKind("frames.second")) }
    }
}
