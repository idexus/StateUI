// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIConformance

/// What the WinUI driver reads by the host's own rather than WinUI's.
extension WinUIDriver {
    func byHost(_ ability: String) -> String? {
        let direction = "read layoutDirection of "
        if ability.hasPrefix(direction), Self.standsLeftToRight.contains(String(ability.dropFirst(direction.count))) {
            return "the direction the host lays it out in: in WinUI it stands left to right, where a layout told right "
                + "to left would mirror its places again and a drawing would be turned"
        }
        if Ability(ability).element == "a private drag source", ["pressDown", "drag", "lift", "cancelPress"].contains(Ability(ability).act) {
            return "the relay's drag reports told by the driver, no drag WinUI began"
        }
        switch Ability(ability).act {
        case "close" where Ability(ability).element == "Popover":
            return "the flyout hidden as a click beside it hides it, no click sent"
        case "openLink": return "the relay's report of an activation told the driver's address, no activation"
        case "dragAndDrop": return "the relay's drag reports told by the driver, no drag WinUI began"
        case "dropFiles": return "the relay's drop report told the driver's files, no drag WinUI began"
        case "sweep": return "the relay's report of the hand handed to the host with its speed, no pointer sent"
        case "pinch", "rotate": return "the relay's report of the manipulation handed to the host, no touch sent"
        case "pressDown", "drag", "lift", "cancelPress":
            return "the relay's report of the press handed to the host, no pointer sent"
        case "hover", "leave": return "the relay's report of the pointer handed to the host, no pointer sent"
        case "tap" where Ability(ability).element == "an item of ItemsView":
            return "the list's selection as a click makes it and the cell's tap handed to the host, no pointer sent"
        case "tap": return "the relay's report of the tap handed to the host, no pointer sent"
        case "longPress": return "the relay's report of the long press handed to the host, no pointer sent"
        case "pan": return "the relay's report of the press dragged handed to the host, no pointer sent"
        case "goBack": return "the title bar's way back chosen as the relay reports it, no button pressed"
        case "toggle" where Ability(ability).element == "SidebarView":
            return "the title bar's sidebar toggle chosen as the relay reports it, no button pressed"
        case "close" where Ability(ability).element == "Page":
            return "the sheet's close chosen as the relay reports it, no button pressed"
        case "activate" where ["ToolbarButton", "ToolbarToggle"].contains(Ability(ability).element):
            return "the bar's action chosen as the relay reports it, no button pressed"
        case "minimize", "restore", "switchAway", "switchBack", "bringToFront":
            return "the relay's report of the window's state handed to the host, no window activated"
        default: break
        }
        if ability == "read the bar a search stands on" {
            return "the search the host's bar holds and the actions it drew, WinUI saying only that its box is loaded"
        }
        if ability == "read collapses of ToolbarSearchField" {
            return "how the host's bar folded its search"
        }
        if ability == "read role of Button" {
            return "the accent WinUI holds for the main action, and the host's own record of the roles it draws no look for"
        }
        if ability == "read background of Canvas" {
            return "the color the host's canvas clears its surface to under its drawing, which WinUI keeps as no brush"
        }
        if ability == "read a share sheet" {
            return "what the host holds of a share sheet a test never shows"
        }
        if Ability(ability).act == "answerShare" {
            return "the host told the driver's answer, no share sheet shown"
        }
        if ability == "read what the screen reader said" {
            return "the relay's own list of what it handed UI Automation to announce"
        }
        if ability == "read what was launched" {
            return "the host's own record of what it handed Windows, which a test holds back from launching"
        }
        if ability.hasPrefix("read rotationX of ") || ability.hasPrefix("read rotationY of ") {
            return "the host's own tip, checked against the projection it laid on the element"
        }
        return nil
    }

    /// The elements whose views stand left to right in WinUI whatever their direction (`WinUIView.directionHolder`):
    /// the layouts and a stack's parts, the drawings, and a web view, whose page says its own.
    static let standsLeftToRight: Set<String> = [
        "Spinner", "Canvas", "Capsule", "Separator", "Ellipse", "Surface", "Grid", "Stack", "Image", "Layout",
        "Line", "Path", "Polygon", "Polyline", "Rectangle", "SafeAreaInset", "ScrollView", "Spacer", "SplitView",
        "WebView", "ZStack",
    ]
}
