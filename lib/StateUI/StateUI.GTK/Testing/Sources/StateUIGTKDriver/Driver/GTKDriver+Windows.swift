// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@_spi(Host) import StateUIConformance

/// What the GTK driver reads of a window, and does to it as its user does: its title, its size and its smallest size
/// as GTK holds them, and its close button.
/// Design: docs/design/host/conformance.md#the-driver
extension GTKDriver {
    /// The window `element` - a window element - is shown in.
    func window(of element: MountedElement) throws -> GTKWindow {
        guard element.type == .window, let controller = renderer?.windows.first(where: { $0.element === element })
        else { throw DriverCannot("find the window of \(element.type.name)") }
        return controller.window
    }

    /// What the window of `element` holds of `property`: its title, the size it asks of the desktop, its smallest,
    /// what it shows behind its pages.
    func windowHolds(_ property: PropertyKey, _ element: MountedElement) throws -> MemberValue? {
        let window = try window(of: element)
        var size: (width: Int32, height: Int32) = (0, 0)
        switch property {
        case WindowContract.title.token:
            return gtk_window_get_title(window.widget.of(GtkWindow.self)).map { String(cString: $0).memberValue }
        case WindowContract.width.token, WindowContract.height.token:
            gtk_window_get_default_size(window.widget.of(GtkWindow.self), &size.width, &size.height)
            return Double(property == WindowContract.width.token ? size.width : size.height).memberValue
        case .isVisible: return (gtk_widget_get_visible(window.widget) != 0).memberValue
        case .background: return Self.fill(of: window.widget).map { StandIns.material(painted: $0).memberValue }
        case .windowKind, .windowValue: return try recorded(property, on: element, view: nil) ?? nil
        case WindowContract.minimumWidth.token, WindowContract.minimumHeight.token:
            gtk_widget_get_size_request(window.widget, &size.width, &size.height)
            return Double(property == WindowContract.minimumWidth.token ? size.width : size.height).memberValue
        default:
            throw DriverCannot(reading: property, of: element)
        }
    }

    /// Closes the window of `element` as its close button does: GTK's request to close it.
    func close(_ element: MountedElement) throws {
        gtk_window_close(try window(of: element).widget.of(GtkWindow.self))
    }
}
