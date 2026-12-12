// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#pragma once

#include "Relay.h"
#include <cmath>
#include <winrt/Microsoft.UI.Input.h>

namespace stateui {
    /// Starts XAML's drag when a control handles the pointer itself.
    struct LocalDragPointer {
        using Args = xaml::Input::PointerRoutedEventArgs;
        using Handler = xaml::Input::PointerEventHandler;

        explicit LocalDragPointer(xaml::UIElement const &source) : on(winrt::make_weak(source)) {
            pressed = winrt::box_value(Handler(guarded("arming a local drag", [this](IInspectable const &sender, Args const &args) {
                auto element = sender.as<xaml::UIElement>();
                auto point = args.GetCurrentPoint(nullptr);
                if (point.PointerDeviceType() == winrt::Microsoft::UI::Input::PointerDeviceType::Touch ||
                    !point.Properties().IsLeftButtonPressed() || !owns(element, args)) return;
                pointer = point.PointerId();
                start = point.Position();
            })));
            moved = winrt::box_value(Handler(guarded("starting a local drag", [this](IInspectable const &sender, Args const &args) {
                auto point = args.GetCurrentPoint(nullptr);
                if (pointer != point.PointerId()) return;
                if (!point.Properties().IsLeftButtonPressed()) return clear();
                auto at = point.Position();
                double distance[2] = {};
                stateui_winui_drag_distance(distance);
                if (std::abs(at.X - start.X) < distance[0] && std::abs(at.Y - start.Y) < distance[1]) return;
                clear();
                auto element = sender.as<xaml::UIElement>();
                auto inView = args.GetCurrentPoint(element);
                element.ReleasePointerCapture(args.Pointer());
                (void)element.StartDragAsync(inView);
            })));
            ended = winrt::box_value(Handler(guarded("ending a local drag press", [this](IInspectable const &, Args const &args) {
                if (pointer == args.Pointer().PointerId()) clear();
            })));
            source.AddHandler(xaml::UIElement::PointerPressedEvent(), pressed, true);
            source.AddHandler(xaml::UIElement::PointerMovedEvent(), moved, true);
            source.AddHandler(xaml::UIElement::PointerReleasedEvent(), ended, true);
            source.AddHandler(xaml::UIElement::PointerCanceledEvent(), ended, true);
            source.AddHandler(xaml::UIElement::PointerCaptureLostEvent(), ended, true);
        }

        ~LocalDragPointer() {
            if (auto source = on.get()) {
                source.RemoveHandler(xaml::UIElement::PointerPressedEvent(), pressed);
                source.RemoveHandler(xaml::UIElement::PointerMovedEvent(), moved);
                source.RemoveHandler(xaml::UIElement::PointerReleasedEvent(), ended);
                source.RemoveHandler(xaml::UIElement::PointerCanceledEvent(), ended);
                source.RemoveHandler(xaml::UIElement::PointerCaptureLostEvent(), ended);
            }
        }

        void clear() { pointer = -1; }

    private:
        static bool owns(xaml::UIElement const &source, Args const &args) {
            for (auto node = args.OriginalSource().try_as<xaml::DependencyObject>(); node;
                 node = xaml::Media::VisualTreeHelper::GetParent(node)) {
                if (auto element = node.try_as<xaml::UIElement>(); element && element.CanDrag()) return element == source;
            }
            return false;
        }

        winrt::weak_ref<xaml::UIElement> on;
        IInspectable pressed{nullptr}, moved{nullptr}, ended{nullptr};
        int64_t pointer = -1;
        winrt::Windows::Foundation::Point start{};
    };
}
