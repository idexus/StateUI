// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// An ItemsView: WinUI's ItemsView over the identities the host gives it. Each
// entry's cell is a panel the host holds the entry in, stood in an
// ItemContainer the relay keeps for the list's life; what the host says waits
// while the list lays its cells out.
// Design: docs/design/platforms/winui/items.md

#include "ItemsGrid.h"
#include "Relay.h"

#include <winrt/Windows.System.h>
#include <winrt/Windows.UI.Core.h>
#include <winrt/Windows.UI.ViewManagement.h>
#include <winrt/Microsoft.UI.Input.h>
#include <winrt/Microsoft.UI.Dispatching.h>
#include <winrt/Microsoft.UI.Xaml.Automation.Peers.h>
#include <winrt/Microsoft.UI.Xaml.Automation.Provider.h>

#include <algorithm>
#include <cmath>
#include <cstring>
#include <deque>
#include <functional>
#include <unordered_map>
#include <unordered_set>
#include <utility>
#include <vector>

using namespace stateui;

namespace peers = winrt::Microsoft::UI::Xaml::Automation::Peers;
namespace provider = winrt::Microsoft::UI::Xaml::Automation::Provider;

namespace {
    void tellShowing(controls::ItemsView const &list, int64_t view);

    /// What the relay keeps of one ItemsView, and the factory its cells come from.
    struct Cells : winrt::implements<Cells, xaml::IElementFactory> {
        explicit Cells(int64_t view) : view(view) {}

        int64_t view;

        /// The list the cells stand in.
        winrt::weak_ref<controls::ItemsView> list;

        winrt::Windows::Foundation::Collections::IObservableVector<IInspectable> source =
            winrt::single_threaded_observable_vector<IInspectable>();

        /// Each identity's kind.
        std::unordered_map<std::wstring, StateUIItemKind> kinds;

        /// Every container made, by its interface, with its panel's number and its kind; and those put aside.
        struct Made {
            int64_t number;
            StateUIItemKind kind;
            winrt::weak_ref<controls::ItemContainer> container;
        };
        std::unordered_map<void *, Made> made;
        std::vector<controls::ItemContainer> aside[StateUIItemKindEdge + 1];

        /// How the entries stand.
        StateUIItemsLayoutKind layoutKind = StateUIItemsLayoutKindList;

        /// Whether the program is selecting, which is not told as the user's selection.
        bool selecting = false;

        /// The scroller the list's handlers hang on - once, however often WinUI loads the list - and how many sets
        /// hang on it.
        winrt::weak_ref<controls::ScrollView> heard;
        int32_t scrollerHandlers = 0;

        /// How deep the list is in asking for cells, and what waits for it to be done.
        int32_t laying = 0;
        std::deque<std::function<void()>> waiting;
        bool draining = false;
        bool released = false;

        /// The item a scroll asked for before the list was loaded brings into view once it is: before, WinUI's list
        /// has no part to bring it with.
        std::function<void()> bringing;

        /// Whether the program's bring is under way, and the scroll its scroller took for it - the last it named
        /// bringing into view since: its end is the bring's.
        bool bringingAsked = false;
        int32_t bringingScroll = -1;

        /// The item and alignment the program's bring asked for, where the scroll it took is to end, and how often it
        /// was asked: a bring asked before the list's first frames are composed ends where it began.
        int32_t bringingIndex = -1;
        int32_t bringingAlignment = 0;
        double bringingX = 0;
        double bringingY = 0;
        int32_t bringingTries = 0;

        /// The wait for the layout of cells just asked for or put aside, after which what stands in view is told.
        winrt::event_token laidOut{};

        xaml::UIElement GetElement(xaml::ElementFactoryGetArgs const &args) {
            try {
                auto identity = winrt::unbox_value_or<winrt::hstring>(args.Data(), L"");
                auto found = kinds.find(std::wstring(identity));
                auto kind = found == kinds.end() ? StateUIItemKindItem : found->second;
                ++laying;
                controls::ItemContainer container{nullptr};
                if (!aside[kind].empty()) {
                    container = aside[kind].back();
                    aside[kind].pop_back();
                } else {
                    container = make(kind);
                }
                if (!released) {
                    callbacks.itemHeld(view, made[winrt::get_abi(container)].number, winrt::to_string(identity).c_str());
                }
                --laying;
                drainLater();
                tellWhenLaidOut();
                return container;
            } catch (...) {
                --laying;
                report("making an ItemsView's cell");
                return controls::ItemContainer{};
            }
        }

        void RecycleElement(xaml::ElementFactoryRecycleArgs const &args) {
            try {
                auto container = args.Element().try_as<controls::ItemContainer>();
                if (!container || released) return;
                auto found = made.find(winrt::get_abi(container));
                if (found == made.end()) return;
                ++laying;
                if (!released) callbacks.itemLetGo(view, found->second.number);
                --laying;
                aside[found->second.kind].push_back(container);
                drainLater();
                tellWhenLaidOut();
            } catch (...) {
                report("putting an ItemsView's cell aside");
            }
        }

        /// A container around a new panel of the host's.
        controls::ItemContainer make(StateUIItemKind kind) {
            int64_t number = 0;
            auto panel = callbacks.itemCell(view, kind, &number);
            controls::ItemContainer container;
            if (panel) container.Child(as<xaml::UIElement>(panel));
            // Brought into view - by the program, by the keyboard moving to it - an item stands clear of what the list
            // keeps clear, whatever the alignment. Design: docs/design/platforms/winui/items.md#scrolling-to-an-item
            container.BringIntoViewRequested(guarded("handling BringIntoViewRequested",
                [weak = get_weak()](IInspectable const &, xaml::BringIntoViewRequestedEventArgs const &args) {
                auto self = weak.get();
                auto owner = self ? self->list.get() : nullptr;
                if (!owner) return;
                auto clear = owner.Padding();
                auto place = args.TargetRect();
                if (self->layoutKind == StateUIItemsLayoutKindRow) {
                    place.X -= static_cast<float>(clear.Left);
                    place.Width += static_cast<float>(clear.Left + clear.Right);
                } else {
                    place.Y -= static_cast<float>(clear.Top);
                    place.Height += static_cast<float>(clear.Top + clear.Bottom);
                }
                args.TargetRect(place);
            }));
            if (panel && kind == StateUIItemKindItem) {
                // A tap on an item is the list's, taken before its container would invoke the item on it; WinUI tells
                // the second of a run as a double tap.
                // A tap on a control inside the item - a button, a field - is the control's: it opens nothing.
                auto cell = as<xaml::UIElement>(panel);
                auto list = view;
                cell.Tapped(guarded("handling an item's Tapped",
                    [list, number](IInspectable const &sender, xaml::Input::TappedRoutedEventArgs const &args) {
                    args.Handled(true);
                    if (!onControl(args.OriginalSource(), sender)) callbacks.itemTapped(list, number, 1);
                }));
                cell.DoubleTapped(guarded("handling an item's DoubleTapped",
                    [list, number](IInspectable const &sender, xaml::Input::DoubleTappedRoutedEventArgs const &args) {
                    args.Handled(true);
                    if (!onControl(args.OriginalSource(), sender)) callbacks.itemTapped(list, number, 2);
                }));
            }
            made[winrt::get_abi(container)] = {number, kind, container};
            return container;
        }

        /// Tells what stands in view once the list has laid out the cells it asked for or put aside: what the view
        /// shows changed, where its scroller may say nothing - a view brought back within an extent cut short.
        void tellWhenLaidOut() {
            if (laidOut || released) return;
            auto owner = list.get();
            if (!owner) return;
            laidOut = owner.LayoutUpdated(guarded("handling LayoutUpdated",
                [weak = get_weak()](IInspectable const &, IInspectable const &) {
                auto self = weak.get();
                if (!self) return;
                auto owner = self->list.get();
                auto token = std::exchange(self->laidOut, {});
                if (!owner) return;
                owner.LayoutUpdated(token);
                if (!self->released) tellShowing(owner, self->view);
            }));
        }

        /// The container holding the cell numbered `number`; null where there is none.
        controls::ItemContainer holding(int64_t number) {
            for (auto const &[_, each] : made) {
                if (each.number == number) return each.container.get();
            }
            return nullptr;
        }

        /// Runs `apply` now, or once the list is done asking for cells, after everything waiting before it.
        void change(std::function<void()> apply) {
            if (laying == 0 && waiting.empty()) {
                apply();
                return;
            }
            waiting.push_back(std::move(apply));
            drainLater();
        }

        void drainLater() {
            if (laying > 0 || waiting.empty() || draining) return;
            draining = true;
            auto self = get_strong();
            auto queue = winrt::Microsoft::UI::Dispatching::DispatcherQueue::GetForCurrentThread();
            queue.TryEnqueue(guarded("handling TryEnqueue", [self] {
                self->draining = false;
                while (!self->waiting.empty() && self->laying == 0) {
                    auto next = std::move(self->waiting.front());
                    self->waiting.pop_front();
                    next();
                }
            }));
        }
    };

    winrt::com_ptr<Cells> cellsOf(controls::ItemsView const &list) {
        winrt::com_ptr<Cells> cells;
        cells.copy_from(winrt::get_self<Cells>(list.ItemTemplate()));
        return cells;
    }

    std::wstring identity(IInspectable const &item) {
        return std::wstring(winrt::unbox_value_or<winrt::hstring>(item, L""));
    }

    /// Tells the host the places of the first and the last entry in view, where WinUI has laid them out.
    void tellShowing(controls::ItemsView const &list, int64_t view) {
        int32_t first = -1;
        int32_t last = -1;
        if (!list.TryGetItemIndex(0.0, 0.0, first) || !list.TryGetItemIndex(1.0, 1.0, last)) return;
        if (first >= 0 && last >= first) callbacks.itemsShowing(view, first, last);
    }

    void centerCheckboxes(controls::ItemsView const &list, bool center) {
        auto key = winrt::box_value(L"ItemContainerCheckboxVerticalAlignment");
        if (center) list.Resources().Insert(key, winrt::box_value(xaml::VerticalAlignment::Center));
        else list.Resources().Remove(key);
    }

    /// The scroller moves across for a row, down otherwise.
    void standScroller(controls::ItemsView const &list, StateUIItemsLayoutKind layoutKind) {
        auto scroller = list.ScrollView();
        if (!scroller) return;
        scroller.HorizontalAnchorRatio(layoutKind == StateUIItemsLayoutKindRow ? 0.5 : 0.0);
        scroller.ContentOrientation(layoutKind == StateUIItemsLayoutKindRow ? controls::ScrollingContentOrientation::Horizontal
                                                                   : controls::ScrollingContentOrientation::Vertical);
    }

    /// Brings the item at `index` where `alignment` says, gliding there or not.
    void bring(controls::ItemsView const &list, int32_t index, int32_t alignment, bool animated) {
        xaml::BringIntoViewOptions options;
        options.AnimationDesired(animated);
        // Nearest leaves the ratios unset: WinUI then moves the item only as far as brings it wholly into view.
        if (alignment != 3) {
            auto ratio = alignment == 0 ? 0.0 : alignment == 1 ? 0.5 : 1.0;
            if (cellsOf(list)->layoutKind == StateUIItemsLayoutKindRow) options.HorizontalAlignmentRatio(ratio);
            else options.VerticalAlignmentRatio(ratio);
        }
        list.StartBringItemIntoView(index, options);
    }
}

extern "C" StateUIObjectRef stateui_winui_items_make(int64_t view) {
    try {
        controls::ItemsView list;
        auto cells = winrt::make_self<Cells>(view);
        cells->list = list;
        list.ItemTemplate(cells.as<xaml::IElementFactory>());
        list.ItemsSource(cells->source);
        list.SelectionMode(controls::ItemsViewSelectionMode::None);
        list.SelectionChanged(guarded("handling SelectionChanged",
            [view](controls::ItemsView const &sender, controls::ItemsViewSelectionChangedEventArgs const &) {
            if (cellsOf(sender)->selecting) return;
            std::vector<std::string> selected;
            for (auto const &item : sender.SelectedItems()) {
                selected.push_back(winrt::to_string(identity(item)));
            }
            std::vector<char const *> identities;
            identities.reserve(selected.size());
            for (auto const &name : selected) identities.push_back(name.c_str());
            callbacks.itemsSelected(view, static_cast<int32_t>(identities.size()), identities.data());
        }));
        list.ItemInvoked(guarded("handling ItemInvoked",
            [view](controls::ItemsView const &, controls::ItemsViewItemInvokedEventArgs const &args) {
            callbacks.itemInvoked(view, winrt::to_string(identity(args.InvokedItem())).c_str());
        }));
        // Return alone on an item holding the keyboard is the list's: it reaches no container, which would select and
        // invoke the item whatever the list selects.
        list.PreviewKeyDown(guarded("handling PreviewKeyDown",
            [view](IInspectable const &, xaml::Input::KeyRoutedEventArgs const &args) {
            using winrt::Microsoft::UI::Input::InputKeyboardSource;
            using winrt::Windows::System::VirtualKey;
            using winrt::Windows::UI::Core::CoreVirtualKeyStates;
            if (args.Key() != VirtualKey::Enter || !args.OriginalSource().try_as<controls::ItemContainer>()) return;
            auto down = [](VirtualKey key) {
                auto state = static_cast<uint32_t>(InputKeyboardSource::GetKeyStateForCurrentThread(key));
                return (state & static_cast<uint32_t>(CoreVirtualKeyStates::Down)) != 0;
            };
            if (down(VirtualKey::Control) || down(VirtualKey::Menu) || down(VirtualKey::Shift)) return;
            args.Handled(true);
            callbacks.itemsReturn(view);
        }));
        list.Loaded(guarded("handling Loaded", [view](IInspectable const &sender, xaml::RoutedEventArgs const &) {
            auto list = sender.as<controls::ItemsView>();
            auto cells = cellsOf(list);
            standScroller(list, cells->layoutKind);
            if (auto scroller = list.ScrollView(); scroller && cells->heard.get() != scroller) {
                cells->heard = winrt::make_weak(scroller);
                cells->scrollerHandlers = 0;
                winrt::weak_ref<controls::ItemsView> weak = list;
                scroller.StateChanged(guarded("handling StateChanged",
                    [weak, view](controls::ScrollView const &sender, IInspectable const &) {
                    if (sender.State() != controls::ScrollingInteractionState::Interaction) return;
                    if (auto list = weak.get()) cellsOf(list)->bringingAsked = false;
                    callbacks.itemsUserScrolled(view);
                }));
                scroller.BringingIntoView(guarded("handling BringingIntoView",
                    [weak](controls::ScrollView const &, controls::ScrollingBringingIntoViewEventArgs const &args) {
                    auto list = weak.get();
                    if (!list) return;
                    auto cells = cellsOf(list);
                    if (!cells->bringingAsked) return;
                    cells->bringingScroll = args.CorrelationId();
                    cells->bringingX = args.TargetHorizontalOffset();
                    cells->bringingY = args.TargetVerticalOffset();
                }));
                scroller.ScrollCompleted(guarded("handling ScrollCompleted",
                    [weak, view](controls::ScrollView const &sender, controls::ScrollingScrollCompletedEventArgs const &args) {
                    auto list = weak.get();
                    if (!list) return;
                    auto cells = cellsOf(list);
                    if (!cells->bringingAsked || args.CorrelationId() != cells->bringingScroll) return;
                    // A scroll that ended short of where its bring was to stand - asked before the list's first frames
                    // were composed - is asked again, a few times at most.
                    auto x = std::clamp(cells->bringingX, 0.0, sender.ScrollableWidth());
                    auto y = std::clamp(cells->bringingY, 0.0, sender.ScrollableHeight());
                    auto fellShort = std::abs(sender.HorizontalOffset() - x) > 1
                        || std::abs(sender.VerticalOffset() - y) > 1;
                    if (fellShort && ++cells->bringingTries < 3) {
                        bring(list, cells->bringingIndex, cells->bringingAlignment, false);
                        return;
                    }
                    cells->bringingAsked = false;
                    callbacks.itemsBrought(view);
                }));
                scroller.PointerWheelChanged(guarded("handling PointerWheelChanged",
                    [view](IInspectable const &, xaml::Input::PointerRoutedEventArgs const &) {
                    callbacks.itemsUserScrolled(view);
                }));
                scroller.ViewChanged(guarded("handling ViewChanged",
                    [weak, view](controls::ScrollView const &, IInspectable const &) {
                    auto list = weak.get();
                    if (!list) return;
                    if (cellsOf(list)->layoutKind == StateUIItemsLayoutKindGrid) itemsGridViewed(list);
                    tellShowing(list, view);
                }));
                // Entries changed stand in view once laid out, where the view may not move at all.
                scroller.ExtentChanged(guarded("handling ExtentChanged",
                    [weak, view](controls::ScrollView const &, IInspectable const &) {
                    if (auto list = weak.get()) tellShowing(list, view);
                }));
                ++cells->scrollerHandlers;
            }
            tellShowing(list, view);
            if (auto bring = std::move(cells->bringing)) {
                cells->bringing = nullptr;
                bring();
            }
        }));
        return detach(list);
    } catch (...) {
        report("making an ItemsView");
        return nullptr;
    }
}

extern "C" int32_t stateui_winui_items_scroller_handlers(StateUIObjectRef handle) {
    try {
        return cellsOf(borrow<controls::ItemsView>(handle))->scrollerHandlers;
    } catch (...) {
        report("counting a list's scroller handlers");
        return -1;
    }
}

extern "C" void stateui_winui_items_set_entries(
    StateUIObjectRef handle, char const *const *identities, int32_t const *kinds, int32_t count,
    int32_t const *removed, int32_t removedCount, int32_t const *inserted, int32_t insertedCount
) {
    try {
        auto list = borrow<controls::ItemsView>(handle);
        auto cells = cellsOf(list);
        std::vector<winrt::hstring> names;
        std::vector<StateUIItemKind> sorts;
        for (int32_t index = 0; index < count; ++index) sorts.push_back(static_cast<StateUIItemKind>(kinds[index]));
        for (int32_t index = 0; index < count; ++index) names.push_back(text(identities[index]));
        std::vector<int32_t> removals(removed, removed + removedCount);
        std::vector<int32_t> insertions(inserted, inserted + insertedCount);
        cells->change([cells, names, sorts, removals, insertions] {
            cells->kinds.clear();
            for (size_t index = 0; index < names.size(); ++index) cells->kinds[std::wstring(names[index])] = sorts[index];
            for (size_t run = 0; run + 1 < removals.size(); run += 2) {
                for (int32_t each = 0; each < removals[run + 1]; ++each) cells->source.RemoveAt(removals[run]);
            }
            for (size_t run = 0; run + 1 < insertions.size(); run += 2) {
                for (int32_t each = 0; each < insertions[run + 1]; ++each) {
                    auto place = insertions[run] + each;
                    cells->source.InsertAt(place, winrt::box_value(names[place]));
                }
            }
        });
    } catch (...) {
        report("setting an ItemsView's entries");
    }
}

extern "C" void stateui_winui_items_set_layout(
    StateUIObjectRef handle, StateUIItemsLayoutKind layoutKind, double spacing, double minimumItemWidth, double estimate
) {
    try {
        auto list = borrow<controls::ItemsView>(handle);
        auto cells = cellsOf(list);
        winrt::weak_ref<controls::ItemsView> weak = list;
        cells->change([cells, weak, layoutKind, spacing, minimumItemWidth, estimate] {
            auto list = weak.get();
            if (!list) return;
            if (list.SelectionMode() == controls::ItemsViewSelectionMode::Multiple
                    && (cells->layoutKind == StateUIItemsLayoutKindList) != (layoutKind == StateUIItemsLayoutKindList)) {
                centerCheckboxes(list, layoutKind == StateUIItemsLayoutKindList);
                if (list.IsLoaded()) readThemeAgain(list);
            }
            cells->layoutKind = layoutKind;
            if (layoutKind == StateUIItemsLayoutKindGrid) {
                list.Layout(itemsGrid(list, minimumItemWidth, spacing, estimate));
            } else {
                controls::StackLayout stack;
                stack.Orientation(layoutKind == StateUIItemsLayoutKindRow ? controls::Orientation::Horizontal : controls::Orientation::Vertical);
                stack.Spacing(spacing);
                list.Layout(stack);
            }
            standScroller(list, layoutKind);
        });
    } catch (...) {
        report("setting an ItemsView's layout");
    }
}

extern "C" void stateui_winui_items_set_padding(
    StateUIObjectRef handle, double left, double top, double right, double bottom
) {
    try {
        auto list = borrow<controls::ItemsView>(handle);
        auto cells = cellsOf(list);
        winrt::weak_ref<controls::ItemsView> weak = list;
        // The template's repeater takes the padding as its margin, inside the scroller: the first rows scroll out
        // from under what stands over the list.
        cells->change([weak, left, top, right, bottom] {
            if (auto list = weak.get()) list.Padding({left, top, right, bottom});
        });
    } catch (...) {
        report("setting an ItemsView's padding");
    }
}

extern "C" void stateui_winui_items_set_selection(
    StateUIObjectRef handle, int32_t mode, char const *const *selected, int32_t count, bool invokable
) {
    try {
        auto list = borrow<controls::ItemsView>(handle);
        auto cells = cellsOf(list);
        std::unordered_set<std::wstring> wanted;
        for (int32_t index = 0; index < count; ++index) wanted.insert(std::wstring(text(selected[index])));
        winrt::weak_ref<controls::ItemsView> weak = list;
        cells->change([cells, weak, mode, wanted, invokable] {
            auto list = weak.get();
            if (!list) return;
            cells->selecting = true;
            // A multiple selection has a checkbox. Keep the system's focus and high contrast indicators.
            if ((mode == 2) != (list.SelectionMode() == controls::ItemsViewSelectionMode::Multiple)) {
                if (cells->layoutKind == StateUIItemsLayoutKindList) centerCheckboxes(list, mode == 2);
                if (mode == 2) {
                    nameThemedBrushes(list, {
                        {L"ItemContainerSelectionVisualBackground", L"#00000000"},
                        {L"ItemContainerSelectionVisualPointerOverBackground", L"#00000000"},
                        {L"ItemContainerSelectionVisualPressedBackground", L"#00000000"},
                        {L"ItemContainerSelectedInnerBorderBrush", L"#00000000"},
                    });
                } else {
                    forgetThemedBrushes(list, L"ItemContainerSelectionVisualBackground");
                }
                if (list.IsLoaded()) readThemeAgain(list);
            }
            list.SelectionMode(
                mode == 2 ? controls::ItemsViewSelectionMode::Multiple
                    : mode == 1 ? controls::ItemsViewSelectionMode::Single : controls::ItemsViewSelectionMode::None);
            list.IsItemInvokedEnabled(invokable);
            for (uint32_t place = 0; place < cells->source.Size(); ++place) {
                auto want = wanted.count(identity(cells->source.GetAt(place))) > 0;
                auto index = static_cast<int32_t>(place);
                if (want != list.IsSelected(index)) {
                    if (want) list.Select(index); else list.Deselect(index);
                }
            }
            cells->selecting = false;
        });
    } catch (...) {
        report("setting an ItemsView's selection");
    }
}

extern "C" void stateui_winui_items_scroll_to(StateUIObjectRef handle, int32_t index, int32_t alignment, bool animated) {
    try {
        auto list = borrow<controls::ItemsView>(handle);
        auto cells = cellsOf(list);
        winrt::weak_ref<controls::ItemsView> weak = list;
        cells->change([cells, weak, index, alignment, animated] {
            auto list = weak.get();
            if (!list) return;
            cells->bringingAsked = true;
            cells->bringingScroll = -1;
            cells->bringingIndex = index;
            cells->bringingAlignment = alignment;
            cells->bringingTries = 0;
            // A list not loaded yet has nowhere to glide from: it brings the item once it is, unanimated.
            if (!list.IsLoaded()) {
                cells->bringing = [weak, index, alignment] {
                    if (auto list = weak.get()) bring(list, index, alignment, false);
                };
                return;
            }
            bring(list, index, alignment, animated);
        });
    } catch (...) {
        report("scrolling an ItemsView to an item");
    }
}

extern "C" void stateui_winui_items_stand_still(StateUIObjectRef handle) {
    try {
        auto list = borrow<controls::ItemsView>(handle);
        auto cells = cellsOf(list);
        cells->released = true;
        cells->bringingAsked = false;
        cells->waiting.clear();
        cells->bringing = nullptr;
        // A scroll by nothing ends the glide under way where the screen shows it: the offsets here are the last heard,
        // behind the glide wherever the thread was busy. Minding snap points, WinUI would count it from those too.
        if (auto scroller = list.ScrollView()) {
            scroller.ScrollBy(0, 0, controls::ScrollingScrollOptions(
                controls::ScrollingAnimationMode::Disabled, controls::ScrollingSnapPointsMode::Ignore));
        }
    } catch (...) {
        report("stopping an ItemsView");
    }
}

extern "C" void stateui_winui_items_release(StateUIObjectRef handle) {
    try {
        auto list = borrow<controls::ItemsView>(handle);
        auto cells = cellsOf(list);
        cells->released = true;
        list.ItemsSource(nullptr);
        // A container refuses to hold nothing: each is let go of whole, and its panel with it.
        for (auto &kind : cells->aside) kind.clear();
        cells->made.clear();
    } catch (...) {
        report("releasing an ItemsView");
    }
}

extern "C" int32_t stateui_winui_items_selected_count(StateUIObjectRef handle) {
    try {
        return static_cast<int32_t>(borrow<controls::ItemsView>(handle).SelectedItems().Size());
    } catch (...) {
        report("counting an ItemsView's selection");
        return 0;
    }
}

extern "C" int32_t stateui_winui_items_selected_at(StateUIObjectRef handle, int32_t index, char *utf8, int32_t capacity) {
    try {
        auto selected = borrow<controls::ItemsView>(handle).SelectedItems();
        if (index < 0 || static_cast<uint32_t>(index) >= selected.Size()) return 0;
        auto words = winrt::to_string(identity(selected.GetAt(static_cast<uint32_t>(index))));
        if (utf8 && capacity > 0) {
            auto count = std::min<size_t>(words.size(), static_cast<size_t>(capacity - 1));
            std::memcpy(utf8, words.data(), count);
            utf8[count] = 0;
        }
        return static_cast<int32_t>(words.size());
    } catch (...) {
        report("reading an ItemsView's selection");
        return 0;
    }
}

extern "C" int32_t stateui_winui_items_mode(StateUIObjectRef handle) {
    try {
        switch (borrow<controls::ItemsView>(handle).SelectionMode()) {
        case controls::ItemsViewSelectionMode::Single: return 1;
        case controls::ItemsViewSelectionMode::Multiple: return 2;
        default: return 0;
        }
    } catch (...) {
        report("reading an ItemsView's mode");
        return 0;
    }
}

extern "C" void stateui_winui_items_choose_as_user(StateUIObjectRef handle, int32_t index) {
    try {
        auto list = borrow<controls::ItemsView>(handle);
        if (list.SelectionMode() == controls::ItemsViewSelectionMode::Multiple && list.IsSelected(index)) {
            list.Deselect(index);
        } else {
            list.Select(index);
        }
    } catch (...) {
        report("choosing an item as the user");
    }
}

extern "C" bool stateui_winui_items_invoke_as_user(StateUIObjectRef cell) {
    try {
        xaml::DependencyObject step = as<xaml::UIElement>(cell);
        while (step && !step.try_as<controls::ItemContainer>()) step = xaml::Media::VisualTreeHelper::GetParent(step);
        if (!step) return false;
        auto peer = peers::FrameworkElementAutomationPeer::CreatePeerForElement(step.as<xaml::UIElement>());
        auto pattern = peer ? peer.GetPattern(peers::PatternInterface::Invoke) : nullptr;
        auto invoke = pattern ? pattern.try_as<provider::IInvokeProvider>() : nullptr;
        if (!invoke) return false;
        invoke.Invoke();
        return true;
    } catch (...) {
        report("opening an item as the user");
        return false;
    }
}

extern "C" void stateui_winui_items_move_to(StateUIObjectRef handle, double x, double y) {
    try {
        auto scroller = borrow<controls::ItemsView>(handle).ScrollView();
        if (!scroller) return;
        scroller.ScrollTo(x, y, controls::ScrollingScrollOptions(controls::ScrollingAnimationMode::Disabled));
    } catch (...) {
        report("moving an ItemsView's view");
    }
}

extern "C" void stateui_winui_items_scroller_state(StateUIObjectRef handle, double *state) {
    for (int index = 0; index < 8; ++index) state[index] = -1;
    try {
        auto list = borrow<controls::ItemsView>(handle);
        auto scroller = list.ScrollView();
        if (!scroller) return;
        state[0] = scroller.ViewportWidth();
        state[1] = scroller.ViewportHeight();
        state[2] = list.ActualWidth();
        state[3] = list.ActualHeight();
        state[4] = static_cast<double>(scroller.HorizontalScrollBarVisibility());
        state[5] = static_cast<double>(scroller.ComputedHorizontalScrollBarVisibility());
        state[6] = winrt::Windows::UI::ViewManagement::UISettings().AutoHideScrollBars() ? 1 : 0;
        state[7] = list.XamlRoot() ? list.XamlRoot().RasterizationScale() : 0;
    } catch (...) {
        report("reading an ItemsView's scroller");
    }
}

extern "C" void stateui_winui_items_offset(StateUIObjectRef handle, double *offset) {
    offset[0] = offset[1] = offset[2] = offset[3] = 0;
    try {
        auto scroller = borrow<controls::ItemsView>(handle).ScrollView();
        if (!scroller) return;
        offset[0] = scroller.HorizontalOffset();
        offset[1] = scroller.VerticalOffset();
        offset[2] = scroller.ScrollableWidth();
        offset[3] = scroller.ScrollableHeight();
    } catch (...) {
        report("reading an ItemsView's view");
    }
}

extern "C" void stateui_winui_items_name(StateUIObjectRef handle, int64_t cell, char const *words) {
    try {
        auto container = cellsOf(borrow<controls::ItemsView>(handle))->holding(cell);
        if (container) xaml::Automation::AutomationProperties::SetName(container, text(words));
    } catch (...) {
        report("naming an ItemsView's row");
    }
}

extern "C" int32_t stateui_winui_items_row_name(StateUIObjectRef handle, int64_t cell, char *utf8, int32_t capacity) {
    try {
        auto container = cellsOf(borrow<controls::ItemsView>(handle))->holding(cell);
        auto peer = container ? peers::FrameworkElementAutomationPeer::CreatePeerForElement(container) : nullptr;
        auto words = peer ? winrt::to_string(peer.GetName()) : std::string();
        if (utf8 && capacity > 0) {
            auto count = std::min<size_t>(words.size(), static_cast<size_t>(capacity - 1));
            std::memcpy(utf8, words.data(), count);
            utf8[count] = 0;
        }
        return static_cast<int32_t>(words.size());
    } catch (...) {
        report("reading an ItemsView's row name");
        return 0;
    }
}
