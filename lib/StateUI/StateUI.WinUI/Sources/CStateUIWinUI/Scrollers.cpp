// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A ScrollView's scroller: WinUI's ScrollViewer around the document the host
// lays out, saying where its view stands and when the user holds it.
// Design: docs/design/platforms/winui/layout.md#scrolling

#include "Relay.h"

#include <winrt/Windows.Foundation.h>

using namespace stateui;

namespace {
    controls::ScrollBarVisibility visibility(bool scrolls, int32_t bar) {
        if (!scrolls) return controls::ScrollBarVisibility::Disabled;
        switch (static_cast<StateUIScrollIndicatorVisibility>(bar)) {
        case StateUIScrollIndicatorVisibilityVisible: return controls::ScrollBarVisibility::Visible;
        case StateUIScrollIndicatorVisibilityNever: return controls::ScrollBarVisibility::Hidden;
        case StateUIScrollIndicatorVisibilityAutomatic: return controls::ScrollBarVisibility::Auto;
        }
        return controls::ScrollBarVisibility::Auto;
    }
}

extern "C" StateUIObjectRef stateui_winui_scroller_make(int64_t view) {
    try {
        controls::ScrollViewer scroller;
        scroller.ViewChanged(guarded("handling ViewChanged",
            [view](IInspectable const &sender, controls::ScrollViewerViewChangedEventArgs const &) {
            auto scroller = sender.as<controls::ScrollViewer>();
            callbacks.scrolled(view, scroller.HorizontalOffset(), scroller.VerticalOffset());
        }));
        // Rows come or gone move how far it reaches, where the view does not move at all.
        auto reaches = guarded("handling a turned reach",
            [view](winrt::Microsoft::UI::Xaml::DependencyObject const &sender,
                   winrt::Microsoft::UI::Xaml::DependencyProperty const &) {
            auto scroller = sender.as<controls::ScrollViewer>();
            callbacks.scrolled(view, scroller.HorizontalOffset(), scroller.VerticalOffset());
        });
        scroller.RegisterPropertyChangedCallback(controls::ScrollViewer::ScrollableHeightProperty(), reaches);
        scroller.RegisterPropertyChangedCallback(controls::ScrollViewer::ScrollableWidthProperty(), reaches);
        scroller.DirectManipulationStarted(guarded("handling DirectManipulationStarted",
            [view](IInspectable const &, IInspectable const &) {
            callbacks.held(view, true);
        }));
        scroller.DirectManipulationCompleted(guarded("handling DirectManipulationCompleted",
            [view](IInspectable const &, IInspectable const &) {
            callbacks.held(view, false);
        }));
        return detach(scroller);
    } catch (...) {
        report("making a scroller");
        return nullptr;
    }
}

extern "C" void stateui_winui_scroller_let_through(StateUIObjectRef handle, bool through) {
    try {
        auto scroller = borrow<controls::ScrollViewer>(handle);
        if (through) scroller.Background(nullptr);
        else scroller.ClearValue(controls::Control::BackgroundProperty());
    } catch (...) {
        report("letting a press through a scroller");
    }
}

extern "C" void stateui_winui_scroller_set(
    StateUIObjectRef handle, StateUIObjectRef content, int32_t orientations, int32_t verticalBar, int32_t horizontalBar
) {
    try {
        auto scroller = borrow<controls::ScrollViewer>(handle);
        // Swift's Orientations bits: 1 across, 2 down.
        auto across = (orientations & 1) != 0;
        auto down = (orientations & 2) != 0;
        scroller.VerticalScrollMode(down ? controls::ScrollMode::Enabled : controls::ScrollMode::Disabled);
        scroller.HorizontalScrollMode(across ? controls::ScrollMode::Enabled : controls::ScrollMode::Disabled);
        scroller.VerticalScrollBarVisibility(visibility(down, verticalBar));
        scroller.HorizontalScrollBarVisibility(visibility(across, horizontalBar));
        auto element = content ? as<xaml::UIElement>(content) : xaml::UIElement{nullptr};
        if (scroller.Content() != element) scroller.Content(element);
    } catch (...) {
        report("setting a scroller");
    }
}

extern "C" void stateui_winui_scroller_move(StateUIObjectRef handle, double x, double y) {
    try {
        borrow<controls::ScrollViewer>(handle).ChangeView(
            winrt::box_value(x).as<winrt::Windows::Foundation::IReference<double>>(),
            winrt::box_value(y).as<winrt::Windows::Foundation::IReference<double>>(), nullptr, true);
    } catch (...) {
        report("moving a scroller");
    }
}

extern "C" void stateui_winui_scroller_offset(StateUIObjectRef handle, double *offset) {
    try {
        auto scroller = borrow<controls::ScrollViewer>(handle);
        offset[0] = scroller.HorizontalOffset();
        offset[1] = scroller.VerticalOffset();
        offset[2] = scroller.ScrollableWidth();
        offset[3] = scroller.ScrollableHeight();
    } catch (...) {
        report("reading a scroller");
    }
}
