// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What assistive technology meets of an element: its automation id, name,
// help text and heading level, and whether it meets the element at all -
// WinUI's AutomationProperties, each cleared back to the control's own where
// the element says nothing.
// Design: docs/design/platforms/winui/controls.md#what-assistive-technology-meets

#include "Relay.h"

#include <algorithm>
#include <cstring>

#include <winrt/Microsoft.UI.Xaml.Automation.h>
#include <winrt/Microsoft.UI.Xaml.Automation.Peers.h>
#include <winrt/Microsoft.UI.Xaml.Automation.Provider.h>

using namespace stateui;
namespace automation = winrt::Microsoft::UI::Xaml::Automation;
namespace peers = winrt::Microsoft::UI::Xaml::Automation::Peers;
namespace provider = winrt::Microsoft::UI::Xaml::Automation::Provider;

namespace {
    using Properties = automation::AutomationProperties;

    /// Writes `utf8` to `property`, or clears it for null.
    void words(xaml::UIElement const &element, xaml::DependencyProperty const &property, char const *utf8) {
        if (utf8) element.SetValue(property, winrt::box_value(text(utf8)));
        else element.ClearValue(property);
    }

    /// The peer assistive technology meets for `handle`; null for an element WinUI gives none.
    peers::AutomationPeer peer(StateUIObjectRef handle) {
        return peers::FrameworkElementAutomationPeer::CreatePeerForElement(metOf(as<IInspectable>(handle)));
    }

    /// How many of what stands in `peer` assistive technology meets, to the deepest part.
    int32_t metWithin(peers::AutomationPeer const &peer) {
        int32_t count = 0;
        auto children = peer.GetChildren();
        if (!children) return 0;
        for (auto const &child : children) {
            if (child.IsControlElement() || child.IsContentElement()) ++count;
            count += metWithin(child);
        }
        return count;
    }

    /// Writes on `ring` what its element says, kept in its Tag - met or left out - or, where it says nothing, the
    /// ring's own rule: met turning, left out still.
    /// Design: docs/design/platforms/winui/controls.md#what-assistive-technology-meets
    void keepPresence(controls::ProgressRing const &ring) {
        auto said = winrt::unbox_value_or<int32_t>(ring.Tag(), -1);
        auto view = said >= 0 ? static_cast<peers::AccessibilityView>(said)
            : ring.IsActive() ? peers::AccessibilityView::Content : peers::AccessibilityView::Raw;
        if (Properties::GetAccessibilityView(ring) != view) Properties::SetAccessibilityView(ring, view);
    }
}

void stateui::holdPresence(controls::ProgressRing const &ring) {
    ring.RegisterPropertyChangedCallback(Properties::AccessibilityViewProperty(),
        [](xaml::DependencyObject const &sender, xaml::DependencyProperty const &) {
            keepPresence(sender.as<controls::ProgressRing>());
        });
}

extern "C" void stateui_winui_set_accessibility(
    StateUIObjectRef handle, char const *identifier, char const *label, char const *hint, int32_t heading,
    StateUIAccessibilityPresence presence
) {
    try {
        // A label's words are what assistive technology meets of it; the border they stand in has no peer.
        auto element = metOf(as<IInspectable>(handle));
        words(element, Properties::AutomationIdProperty(), identifier);
        words(element, Properties::NameProperty(), label);
        words(element, Properties::HelpTextProperty(), hint);
        if (heading > 0) Properties::SetHeadingLevel(element, static_cast<peers::AutomationHeadingLevel>(std::min(heading, 9)));
        else element.ClearValue(Properties::HeadingLevelProperty());
        if (auto ring = element.try_as<controls::ProgressRing>()) {
            auto view = presence == StateUIAccessibilityPresenceMet ? peers::AccessibilityView::Content
                : peers::AccessibilityView::Raw;
            ring.Tag(presence == StateUIAccessibilityPresenceOwn ? IInspectable{nullptr}
                : winrt::box_value(static_cast<int32_t>(view)));
            keepPresence(ring);
        } else switch (presence) {
        case StateUIAccessibilityPresenceOwn: element.ClearValue(Properties::AccessibilityViewProperty()); break;
        case StateUIAccessibilityPresenceMet: Properties::SetAccessibilityView(element, peers::AccessibilityView::Content); break;
        case StateUIAccessibilityPresenceSkipped:
        case StateUIAccessibilityPresenceSkippedWithParts: Properties::SetAccessibilityView(element, peers::AccessibilityView::Raw); break;
        }
        // The words a button or a link holds are met as an element of their own where WinUI meets its content: left out
        // with the control.
        if (auto caption = captionOf(element)) {
            if (presence == StateUIAccessibilityPresenceSkippedWithParts)
                Properties::SetAccessibilityView(caption, peers::AccessibilityView::Raw);
            else caption.ClearValue(Properties::AccessibilityViewProperty());
        }
    } catch (...) {
        report("telling assistive technology of an element");
    }
}

extern "C" int32_t stateui_winui_automation_words(StateUIObjectRef handle, int32_t what, char *utf8, int32_t capacity) {
    try {
        auto met = peer(handle);
        if (!met) return 0;
        winrt::hstring said;
        if (what == 3) {
            auto valued = met.GetPattern(peers::PatternInterface::Value).try_as<provider::IValueProvider>();
            said = valued ? valued.Value() : winrt::hstring();
        } else {
            said = what == 0 ? met.GetName() : what == 1 ? met.GetHelpText() : met.GetAutomationId();
        }
        auto read = winrt::to_string(said);
        if (utf8 && capacity > 0) {
            auto count = std::min(static_cast<int32_t>(read.size()), capacity - 1);
            std::memcpy(utf8, read.data(), count);
            utf8[count] = 0;
        }
        return static_cast<int32_t>(read.size());
    } catch (...) {
        report("reading what assistive technology meets");
        return 0;
    }
}

extern "C" int32_t stateui_winui_automation_control_type(StateUIObjectRef handle) {
    try {
        auto met = peer(handle);
        return met ? static_cast<int32_t>(met.GetAutomationControlType()) : -1;
    } catch (...) {
        report("reading what assistive technology meets");
        return -1;
    }
}

extern "C" void stateui_winui_automation_facts(StateUIObjectRef handle, int32_t *facts) {
    try {
        int32_t read[] = {0, 0, 0, 0};
        if (auto met = peer(handle)) {
            read[0] = static_cast<int32_t>(met.GetHeadingLevel());
            read[1] = met.IsControlElement();
            read[2] = met.IsContentElement();
            read[3] = metWithin(met);
        }
        std::memcpy(facts, read, sizeof read);
    } catch (...) {
        report("reading what assistive technology meets");
    }
}
