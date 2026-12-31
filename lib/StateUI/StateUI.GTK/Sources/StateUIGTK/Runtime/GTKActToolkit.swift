// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// GTK's part of the acts every host performs (`HostActPerformer`): the clock and the zones as GLib has them, a
/// question in libadwaita's alert dialog over the window the user is in, a word to the screen reader, the focus, a
/// value kept, a list scrolled to an item, and the application's own acts.
/// Design: docs/design/host/runtime.md#acts
@MainActor
final class GTKActToolkit: ActToolkit {
    private unowned let runtime: GTKRuntime

    init(runtime: GTKRuntime) {
        if Self.announcedForTesting != nil { Self.announcedForTesting = [] }
        self.runtime = runtime
    }

    let host = "GTK"

    func localDateTime() -> LocalDateTime {
        let zone = GTKEnvironment.localZone()
        defer { g_time_zone_unref(zone) }
        let now = g_date_time_new_now(zone)!
        defer { g_date_time_unref(now) }
        return LocalDateTime(
            date: LocalDate(
                year: Int(g_date_time_get_year(now)), month: Int(g_date_time_get_month(now)),
                day: Int(g_date_time_get_day_of_month(now))),
            time: LocalTime(
                hour: Int(g_date_time_get_hour(now)), minute: Int(g_date_time_get_minute(now)),
                second: Int(g_date_time_get_second(now)), millisecond: Int(g_date_time_get_microsecond(now) / 1000)))
    }

    /// Taken at the day's noon, or now where no day is given; nil for a zone GLib does not know, or no such day.
    func utcOffset(of name: String?, on day: LocalDate?) -> Int? {
        guard let zone = name.map({ g_time_zone_new_identifier($0) }) ?? GTKEnvironment.localZone() else { return nil }
        defer { g_time_zone_unref(zone) }

        let moment = day.map { g_date_time_new(zone, Int32($0.year), Int32($0.month), Int32($0.day), 12, 0, 0) }
            ?? g_date_time_new_now(zone)
        guard let moment else { return nil }
        defer { g_date_time_unref(moment) }
        return Int(g_date_time_get_utc_offset(moment) / 60_000_000)
    }

    /// Design: docs/design/platforms/gtk/runtime.md#questions-for-the-user
    func show(
        _ question: HostQuestion, over window: MountedElement?,
        answered: @escaping (Result<HostQuestion.Given, ActFailure>) -> Void
    ) -> MountedElement? {
        guard let window = runtime.window(asked: window), let element = runtime.element(of: window) else { return nil }
        GTKQuestion(question) { answered(.success($0)) }.show(over: window)
        return element
    }

    func announce(_ words: String) {
        Self.announcedForTesting?.append(words)
        guard let window = runtime.userWindow, Self.reachesAScreenReader(window.widget) else { return }
        gtk_accessible_announce(window.widget.opaque, words, GTK_ACCESSIBLE_ANNOUNCEMENT_PRIORITY_MEDIUM)
    }

    /// GNOME offers an application no share sheet: the act fails with that reason.
    func share(
        _ shared: HostShare, over window: MountedElement?, answered: @escaping (Result<ShareResult, ActFailure>) -> Void
    ) -> MountedElement? {
        let element = runtime.window(asked: window).flatMap(runtime.element(of:))
        answered(.failure(ActFailure("GNOME offers an application no share sheet")))
        return element
    }

    func writeClipboard(_ words: String, answered: @escaping (Result<Void, ActFailure>) -> Void) {
        GTKClipboard.write(words)
        answered(.success(()))
    }

    func readClipboard(answered: @escaping (Result<String?, ActFailure>) -> Void) {
        GTKClipboard.read { answered(.success($0)) }
    }

    /// Shows the application in `theme`: libadwaita's color scheme, the system's own for the system's.
    func useTheme(_ theme: Theme?) {
        let scheme: AdwColorScheme = switch theme {
        case .light?: ADW_COLOR_SCHEME_FORCE_LIGHT
        case .dark?: ADW_COLOR_SCHEME_FORCE_DARK
        case nil: ADW_COLOR_SCHEME_DEFAULT
        }
        adw_style_manager_set_color_scheme(adw_style_manager_get_default(), scheme)
    }

    /// Draws the application's controls in `accent` - libadwaita's accent colors - where the user chooses none for
    /// the desktop, libadwaita's own again where nil; GNOME 47 on, the user's stands. The accent drawn is reported
    /// again.
    func useAccentColor(_ accent: Color?) -> Bool {
        guard !GTKEnvironment.userChoosesAccent else { return false }
        GTKStyleSheet.accent(accent.flatMap { GTKBrush.rgba($0.memberValue) }, variables: GTKEnvironment.offersAccent)
        CoreLink().setAccentColor(GTKEnvironment.accent)
        return true
    }

    /// The keyboard GNOME shows on a touch screen stands for the field holding the focus in the window asked: the
    /// field lets the focus go, and the keyboard goes down. Whether a field held it.
    func hideOnScreenKeyboard(in window: MountedElement?) -> Bool {
        guard let window = runtime.window(asked: window), let root = gtk_widget_get_root(window.widget),
              let held = gtk_root_get_focus(root),
              [gtk_text_get_type(), gtk_text_view_get_type()].contains(where: {
                  g_type_check_instance_is_a(held.of(GTypeInstance.self), $0) != 0
              })
        else { return false }
        gtk_root_set_focus(root, nil)
        return true
    }

    /// GTK hands a container's keyboard to a part of it - a list to its row - and may answer that it took none: where
    /// the focus stands answers.
    func focus(_ element: MountedElement) -> Bool? {
        guard let view = (element.native as? GTKElement)?.view else { return nil }
        gtk_widget_grab_focus(view.widget)
        return Self.holdsTheKeyboard(view.widget)
    }

    /// GTK leaves the focus nowhere.
    func unfocus(_ element: MountedElement) -> Bool {
        guard let view = (element.native as? GTKElement)?.view else { return false }
        if Self.holdsTheKeyboard(view.widget), let root = gtk_widget_get_root(view.widget) { gtk_root_set_focus(root, nil) }
        return true
    }

    /// Whether the keyboard's focus stands on `widget` or a part of it.
    private static func holdsTheKeyboard(_ widget: GTKWidget) -> Bool {
        guard let root = gtk_widget_get_root(widget), let focus = gtk_root_get_focus(root) else { return false }
        return focus == widget || gtk_widget_is_ancestor(focus, widget) != 0
    }

    func keep(_ call: HostActCall) -> Bool {
        switch call.act {
        case .persistValue:
            GTKKeptValues.keep(call, applicationID: runtime.applicationID)
        case .persistSceneValue:
            let scenes = runtime.scenes
            if scenes.keep(call.arguments), let text = scenes.changed(root: runtime.runtime.tree.root) {
                GTKKeptValues.writeScenes(text, applicationID: runtime.applicationID)
            }
        default:
            return false
        }
        return true
    }

    /// An ItemsView's scroll to an item.
    func performOwn(_ call: HostActCall) -> Bool {
        guard call.act == .scrollTo else { return false }
        let core = runtime.runtime.core
        do {
            let element = try runtime.runtime.tree.element(for: call)
            guard let items = (element.native as? GTKElement)?.view as? GTKItemsView else {
                core.fail(call, "scrollTo is an act of an ItemsView", log: log)
                return true
            }
            items.scroll(
                to: call.arguments.value(1)?.string ?? "",
                alignment: call.arguments.value(2).flatMap(ScrollAlignment.init(memberValue:)) ?? .nearest,
                answering: call)
        } catch {
            core.fail(call, error.reason, log: log)
        }
        return true
    }

    /// An act the application registered: its own, or one on its own element.
    func performRegistered(_ call: HostActCall) -> Bool {
        GTKInterop.acts.perform(
            call, in: runtime.runtime.tree, core: runtime.runtime.core, view: { ($0.native as? GTKElement)?.view },
            log: log)
    }

    func log(_ message: String) {
        GTKRuntime.log.error(message)
    }
}

extension GTKActToolkit {
    /// What the host asked GTK to announce, in order, where a test listens; nil, and nothing kept, where none does.
    static var announcedForTesting: [String]?

    /// Whether what `widget` announces reaches a screen reader: through GTK's AT-SPI context alone. Without the
    /// accessibility bus GTK stands a context of no assistive technology, which GTK 4.14 announces through a call it
    /// lacks - a crash.
    /// Design: docs/design/platforms/gtk/controls.md#what-assistive-technology-meets
    static func reachesAScreenReader(_ widget: GTKWidget) -> Bool {
        let atSpi = g_type_from_name("GtkAtSpiContext")
        guard atSpi != 0, let context = gtk_accessible_get_at_context(widget.opaque) else { return false }
        defer { g_object_unref(UnsafeMutableRawPointer(context)) }
        return g_type_check_instance_is_a(UnsafeMutablePointer<GTypeInstance>(context), atSpi) != 0
    }
}
