// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What stands in a layout beside its controls: a separator, a panel holding a
// line in the theme's divider stroke, one pixel thick both ways - the stack
// stretches it across, and assistive technology meets it as a separator; and
// the acrylic under an inset content passes under.
// Design: docs/design/host/layout.md#a-separator-in-a-stack
// Design: docs/design/host/layout.md#a-scrolling-boundary

#include "Relay.h"

#include <winrt/Microsoft.UI.Xaml.Automation.Peers.h>
#include <winrt/Microsoft.UI.Xaml.Markup.h>
#include <winrt/Microsoft.UI.Xaml.Shapes.h>

using namespace stateui;
namespace peers = winrt::Microsoft::UI::Xaml::Automation::Peers;
namespace shapes = winrt::Microsoft::UI::Xaml::Shapes;

namespace {
    struct StateUIStackPartPeer : peers::FrameworkElementAutomationPeerT<StateUIStackPartPeer> {
        explicit StateUIStackPartPeer(xaml::FrameworkElement const &owner) : FrameworkElementAutomationPeerT(owner) {}

        peers::AutomationControlType GetAutomationControlTypeCore() {
            return peers::AutomationControlType::Separator;
        }
    };

    struct StateUISeparator : controls::GridT<StateUISeparator> {
        peers::AutomationPeer OnCreateAutomationPeer() {
            IInspectable self = *this;
            return winrt::make<StateUIStackPartPeer>(self.as<xaml::FrameworkElement>());
        }
    };
}

extern "C" StateUIObjectRef stateui_winui_separator_make(void) {
    try {
        auto separator = winrt::make<StateUISeparator>().as<controls::Grid>();
        separator.Children().Append(xaml::Markup::XamlReader::Load(
            L"<Rectangle xmlns=\"http://schemas.microsoft.com/winfx/2006/xaml/presentation\""
            L" MinWidth=\"1\" MinHeight=\"1\" Fill=\"{ThemeResource DividerStrokeColorDefaultBrush}\"/>")
            .as<shapes::Rectangle>());
        return detach(separator);
    } catch (...) {
        report("making a separator");
        return nullptr;
    }
}

extern "C" StateUIObjectRef stateui_winui_acrylic_make(void) {
    try {
        return detach(xaml::Markup::XamlReader::Load(
            L"<Border xmlns=\"http://schemas.microsoft.com/winfx/2006/xaml/presentation\">"
            L"<Border.Style><Style TargetType=\"Border\">"
            L"<Setter Property=\"Background\" Value=\"{ThemeResource AcrylicInAppFillColorDefaultBrush}\"/>"
            L"</Style></Border.Style></Border>")
            .as<controls::Border>());
    } catch (...) {
        report("making an acrylic");
        return nullptr;
    }
}

extern "C" void stateui_winui_acrylic_tint(
    StateUIObjectRef handle, bool tinted, uint32_t argb, float opacity, float tintOpacity
) {
    try {
        auto border = borrow<controls::Border>(handle);
        if (tinted) border.Background(ground(StateUIGroundAcrylic, argb, opacity, tintOpacity));
        else border.ClearValue(controls::Border::BackgroundProperty());
    } catch (...) {
        report("tinting an acrylic");
    }
}
