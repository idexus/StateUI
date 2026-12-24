// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#include "ItemsGrid.h"

#include <algorithm>
#include <cmath>
#include <limits>
#include <set>
#include <utility>
#include <vector>

using namespace stateui;

using winrt::Windows::Foundation::Rect;
using winrt::Windows::Foundation::Size;

namespace {
    /// Rows of as many columns as the host layer counts in the width. An item stands by its place alone, never by the
    /// item laid out before it, so whichever items show stand in their columns.
    struct ItemsGrid : controls::VirtualizingLayoutT<ItemsGrid> {
        ItemsGrid(controls::ItemsView const &list, double minimum, double spacing)
            : list(list), minimum(minimum), spacing(spacing) {
            // The arrows move through the items as they are read: along a row, then to the next.
            SetIndexBasedLayoutOrientation(controls::IndexBasedLayoutOrientation::LeftToRight);
        }

        Size MeasureOverride(controls::VirtualizingLayoutContext const &context, Size const &available) {
            held.clear();
            auto count = context.ItemCount();
            auto window = context.RealizationRect();
            if (count <= 0) return Size(0, 0);
            if (available.Width != wide) {
                wide = available.Width;
                callbacks.itemsColumns(wide, minimum, spacing, &columns, &column);
            }
            rows = (count + columns - 1) / columns;
            // The first item says how tall every row stands, so it is laid out in each pass, whichever rows show: measured
            // with no bound, it has WinUI measure the grid again as it grows.
            auto first = context.GetOrCreateElementAt(0);
            first.Measure(Size(static_cast<float>(column), std::numeric_limits<float>::infinity()));
            tall = first.DesiredSize().Height;
            // The rows WinUI asks for, and those the scroller shows, which WinUI may not have heard of yet.
            std::set<int32_t> places;
            for (auto [from, to] : {shown(window), shown(viewed())}) {
                for (auto index = from * columns; index < (std::min)(to * columns, count); ++index) places.insert(index);
            }
            // An item brought into view from out of it is laid out where it stands, for the scroller to move there.
            if (auto brought = context.RecommendedAnchorIndex(); brought >= 0 && brought < count) places.insert(brought);
            for (auto index : places) {
                if (index > 0) context.GetOrCreateElementAt(index).Measure(Size(static_cast<float>(column), static_cast<float>(tall)));
            }
            held.assign(places.begin(), places.end());
            return Size(available.Width, static_cast<float>(rows * step() - spacing));
        }

        Size ArrangeOverride(controls::VirtualizingLayoutContext const &context, Size const &final) {
            auto place = [&](int32_t index) {
                context.GetOrCreateElementAt(index).Arrange(Rect(
                    static_cast<float>((index % columns) * (column + spacing)), static_cast<float>((index / columns) * step()),
                    static_cast<float>(column), static_cast<float>(tall)));
            };
            // The first, laid out for its height, stands in its place though no row shown holds it.
            if (context.ItemCount() > 0 && (held.empty() || held.front() != 0)) place(0);
            for (auto index : held) place(index);
            return final;
        }

        /// The items stand in other places now, and the first may be another.
        void OnItemsChangedCore(
            controls::VirtualizingLayoutContext const &, IInspectable const &,
            winrt::Microsoft::UI::Xaml::Interop::NotifyCollectionChangedEventArgs const &
        ) {
            try {
                InvalidateMeasure();
            } catch (...) {
                report("taking a grid's changed items");
            }
        }

        /// The scroller's view moved: a row it shows that is not laid out is laid out now.
        void viewMoved() {
            auto [from, to] = shown(viewed());
            for (auto row = from; row < to; ++row) {
                if (!std::binary_search(held.begin(), held.end(), row * columns)) return InvalidateMeasure();
            }
        }

    private:
        winrt::weak_ref<controls::ItemsView> list;
        double minimum;
        double spacing;

        /// The width the columns were counted in, how many there are, and how wide one stands.
        double wide = -1;
        int32_t columns = 1;
        double column = 0;

        /// How many rows the items make.
        int32_t rows = 0;

        /// How tall every item stands: the first, as the last pass measured it.
        double tall = 0;

        /// The items laid out in the last measure, in their order.
        std::vector<int32_t> held;

        /// How far one row stands from the next, a point at least.
        double step() const { return (std::max)(1.0, tall + spacing); }

        /// The rows standing in `window`: from the first of them to the one past the last.
        std::pair<int32_t, int32_t> shown(Rect const &window) const {
            if (window.Height <= 0) return {0, 0};
            auto row = [&](double at) { return static_cast<int32_t>(std::clamp(at / step(), 0.0, static_cast<double>(rows))); };
            return {row(window.Y), row(std::ceil((window.Y + window.Height) / step()) * step())};
        }

        /// What the list's scroller shows, among the rows; nothing before it has one.
        Rect viewed() const {
            auto owner = list.get();
            auto scroller = owner ? owner.ScrollView() : nullptr;
            if (!scroller) return Rect(0, 0, 0, 0);
            return Rect(0, static_cast<float>(scroller.VerticalOffset() - owner.Padding().Top), 0,
                        static_cast<float>(scroller.ViewportHeight()));
        }
    };
}

controls::VirtualizingLayout stateui::itemsGrid(controls::ItemsView const &list, double minimum, double spacing) {
    return winrt::make<ItemsGrid>(list, minimum, spacing);
}

void stateui::itemsGridViewed(controls::ItemsView const &list) {
    if (auto grid = list.Layout().try_as<controls::IVirtualizingLayoutOverrides>()) {
        winrt::get_self<ItemsGrid>(grid)->viewMoved();
    }
}
