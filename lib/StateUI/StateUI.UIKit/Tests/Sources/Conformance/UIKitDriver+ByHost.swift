// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUIConformance

/// What the UIKit driver reaches past UIKit: the acts it hands to the host's own entry, as UIKit lets a test send no
/// touch and moves no scene, and the reads of what the host keeps. A member proven only that way is the host's own -
/// ✓.
/// Design: docs/design/platforms/uikit/conformance.md#what-goes-past-uikit
extension UIKitDriver {
    func byHost(_ ability: String) -> String? {
        let taken = Ability(ability)
        if taken.element == "a private drag source", ["pressDown", "drag", "lift", "cancelPress"].contains(taken.act) {
            return "the drag interaction's phases told by the driver, no drag session"
        }
        switch taken.act {
        case "tap" where taken.element == "an item of ItemsView":
            return "the collection's delegate told, no touch"
        case "tap", "longPress", "pan", "sweep", "notch", "pinch", "rotate", "hover", "leave", "drag", "pressDown", "lift",
             "cancelPress":
            return "the view's listening handed the recognizer's states, no touch sent"
        case "accessibilityPress":
            return "VoiceOver's activation, else a tap the view's listening is handed, no touch sent"
        case "choose" where taken.element == "Picker":
            return "the host's choice called, not the menu's action"
        case "answer":
            return "the host's response called, not the alert's action"
        case "dragAndDrop":
            return "the drag and drop interactions' handlers called, no drag session"
        case "dropFiles":
            return "the drop interaction's handler told the driver's files, no drag session"
        case "close" where taken.element == "Popover":
            return "the popover taken away and its delegate told, no tap beside it"
        case "answerShare":
            return "the host's completion called with the driver's answer, no activity chosen"
        case "answerFiles":
            return "the host's response called with the driver's files, not the picker's choice"
        case "openLink":
            return "the host's entry the scene's delegate calls, as no URL context can be made"
        case "switchAway", "switchBack", "bringToFront", "minimize", "restore", "close":
            return "the host told the scene's phase, no scene moved"
        case "endContent":
            return "the navigation delegate told, no web process ended"
        case "pressKeys":
            return "the window's or the main menu's key command performed, no key pressed"
        case "choose" where taken.element == "ItemsView", "activate" where taken.element == "an item of ItemsView":
            return "the collection's delegate told, no touch"
        case "open" where taken.element == "MapMarker":
            return "the map's delegate told of the callout's button, no touch"
        default: break
        }
        switch ability {
        case "read isOn of Toggle(checkbox)":
            return "the host's own flag, not the button's state"
        case "read selectedIndex of Picker": return "the selection the host keeps, not the menu's"
        case "read options of Picker": return "the options the host wrote, not the menu's"
        case "read placeholder of Picker": return "the placeholder the host wrote, not the button's caption"
        case "read the menu of Window": return "the host's menu bar entries, not UIKit's main menu"
        case "read keyboardShortcut of ToolbarButton": return "the host's own record; UIKit holds no shortcut on a bar's item"
        case "read showsSidebarToggle of SidebarView":
            return "the visibility the host gave UIKit's own sidebar button, which the sidebar view hands out bare"
        case "read sidebarBackground of SidebarView":
            return "the sidebar view's material for a sidebar beside the detail, which an iPhone's room never shows"
        case "read what the screen reader said": return "the host's own list of what it announced"
        case "read a question": return "the buttons' captions the host keeps"
        case "read a file dialog": return "the host's own record of the picker it presented"
        case "read what was launched":
            return "the host's own record of what it handed iOS, which a test holds back from launching"
        default: break
        }
        if taken.readsATransform { return "the host's own transform, checked against the layer it composed itself" }
        if ability.hasPrefix("read fill of ") {
            return "a figure's blur or glass as the host gave its effect, which UIKit reads no style of"
        }
        if ability.hasPrefix("read background of "), ["Surface", "Grid", "Stack", "Spacer", "ZStack"].contains(taken.element) {
            return "a blur's or glass's effect as the host gave it, which UIKit reads no style of"
        }
        return nil
    }
}
