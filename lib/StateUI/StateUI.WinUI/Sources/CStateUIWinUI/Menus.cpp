// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Menus: a view's context menu - WinUI's MenuFlyout on the element, opened by
// a right click, the menu key, a long press - and a window's menu bar, WinUI's
// MenuBar. Both are written from the same flat entries - items, separators
// and submenus - an item with its picture and its destructive mark, each
// item's choice told through `menuChosen` with the actions of this menu.
// Design: docs/design/platforms/winui/pages.md#menus

#include "Automation.h"

#include <winrt/Microsoft.UI.Xaml.Automation.h>

#include <algorithm>
#include <functional>
#include <memory>
#include <cstring>
#include <string>
#include <string_view>
#include <vector>

using namespace stateui;
using Entries = winrt::Windows::Foundation::Collections::IVector<controls::MenuFlyoutItemBase>;

namespace {
    /// Gives `entry` the identifier whatever drives the application finds it by; none for an empty one.
    void identify(xaml::UIElement const &entry, char const *identifier) {
        if (identifier && *identifier) {
            xaml::Automation::AutomationProperties::SetAutomationId(entry, text(identifier));
        }
    }

    std::shared_ptr<void> menuActions(void *snapshot) {
        callbacks.menuRetain(snapshot);
        return std::shared_ptr<void>(snapshot, callbacks.menuRelease);
    }

    /// Writes a menu's flat entries into the lists they belong to, each of its `StateUIMenuEntry` kind. On a bar, a menu
    /// at the top is one of the bar's own. An item's shortcut is WinUI's accelerator on a bar and in a button's menu, whose words WinUI
    /// shows beside it; a context menu's item only shows its words, its accelerator held disabled.
    struct Writer {
        int64_t view;
        controls::MenuBar bar{nullptr};
        std::vector<Entries> levels;
        std::shared_ptr<void> snapshot;
        int32_t chosen = 0;
        /// Whether a context menu is written, whose items only show their shortcuts.
        bool showsShortcutsOnly = false;
        /// The rows of the picker's group being written - each held weakly with the mark it was written with - and
        /// the name the group's rows share; none outside a group.
        std::shared_ptr<std::vector<std::pair<winrt::weak_ref<controls::RadioMenuFlyoutItem>, bool>>> rows;
        std::wstring groupName;

        void write(int32_t number, char const *title, bool enabled, char const *identifier, char const *icon,
                   bool destructive, int32_t key, int32_t modifiers, bool givesWay) {
            auto kind = static_cast<StateUIMenuEntry>(number);
            if (kind == StateUIMenuEntrySubmenuEnd) {
                if (levels.size() > (bar ? 0u : 1u)) levels.pop_back();
                return;
            }
            if (bar && levels.empty()) {
                if (kind != StateUIMenuEntrySubmenuStart) return;
                controls::MenuBarItem menu;
                menu.Title(text(title));
                menu.IsEnabled(enabled);
                identify(menu, identifier);
                bar.Items().Append(menu);
                levels.push_back(menu.Items());
                return;
            }
            switch (kind) {
            case StateUIMenuEntryChoicesStart: {
                // WinUI checks one radio item of a group name in the whole process: each group's name is its own.
                static int64_t groups = 0;
                groupName = L"stateui.choices." + std::to_wstring(groups++);
                rows = std::make_shared<std::vector<std::pair<winrt::weak_ref<controls::RadioMenuFlyoutItem>, bool>>>();
                break;
            }
            case StateUIMenuEntryChoicesEnd:
                groupName.clear();
                rows = nullptr;
                break;
            case StateUIMenuEntryItem:
            case StateUIMenuEntryItemOff:
            case StateUIMenuEntryItemOn: {
                controls::MenuFlyoutItem item{nullptr};
                if (kind == StateUIMenuEntryItem) item = controls::MenuFlyoutItem();
                else if (rows) item = controls::RadioMenuFlyoutItem();
                else item = controls::ToggleMenuFlyoutItem();
                // A row takes its group's name before its mark: WinUI unchecks every other checked item of the name it
                // holds as it is checked - the empty name, before one is given.
                if (rows) {
                    auto row = item.as<controls::RadioMenuFlyoutItem>();
                    row.GroupName(groupName);
                    rows->emplace_back(winrt::make_weak(row), kind == StateUIMenuEntryItemOn);
                }
                if (kind != StateUIMenuEntryItem)
                    item.as<controls::ToggleMenuFlyoutItem>().IsChecked(kind == StateUIMenuEntryItemOn);
                item.Text(text(title));
                item.IsEnabled(enabled);
                identify(item, identifier);
                if (auto pictured = pictureIcon(icon)) item.Icon(pictured);
                if (destructive)
                    markDestructive(item, {L"MenuFlyoutItemForeground", L"MenuFlyoutItemForegroundPointerOver",
                                           L"MenuFlyoutItemForegroundPressed"});
                if (key != 0) {
                    auto held = accelerator(key, modifiers, givesWay);
                    if (showsShortcutsOnly) {
                        held.IsEnabled(false);
                        item.KeyboardAcceleratorTextOverride(acceleratorText(key, modifiers));
                    }
                    item.KeyboardAccelerators().Append(held);
                }
                item.Click(guarded("handling Click",
                    [view = view, snapshot = snapshot, place = chosen++, group = rows, kind](
                        IInspectable const &sender, xaml::RoutedEventArgs const &) {
                    // WinUI turned a setting over by itself: it stands as the tree says, which writes the menu again as that
                    // moves.
                    if (!group && kind != StateUIMenuEntryItem)
                        sender.as<controls::ToggleMenuFlyoutItem>().IsChecked(kind == StateUIMenuEntryItemOn);
                    callbacks.menuChosen(view, snapshot.get(), place);
                    // A row checks itself as it is chosen: its group stands as written until the menu is written again,
                    // which a choice the tree took has done by now.
                    if (!group) return;
                    for (auto const &[weak, checked] : *group)
                        if (auto row = weak.get(); row && !checked) row.IsChecked(false);
                    for (auto const &[weak, checked] : *group)
                        if (auto row = weak.get(); row && checked) row.IsChecked(true);
                }));
                levels.back().Append(item);
                break;
            }
            case StateUIMenuEntrySeparator:
                levels.back().Append(controls::MenuFlyoutSeparator());
                break;
            case StateUIMenuEntrySubmenuEnd:
                break;
            case StateUIMenuEntrySubmenuStart: {
                controls::MenuFlyoutSubItem sub;
                sub.Text(text(title));
                sub.IsEnabled(enabled);
                if (auto pictured = pictureIcon(icon)) sub.Icon(pictured);
                identify(sub, identifier);
                levels.back().Append(sub);
                levels.push_back(sub.Items());
                break;
            }
            }
        }
    };

    /// The entries as a test reads them: items by caption, "!" before one that cannot be chosen, "-" a separator,
    /// a submenu's entries in brackets after its caption, ";" between.
    std::wstring described(Entries const &entries) {
        std::wstring text;
        for (auto const &entry : entries) {
            if (!text.empty()) text += L";";
            if (entry.try_as<controls::MenuFlyoutSeparator>()) {
                text += L"-";
            } else if (auto sub = entry.try_as<controls::MenuFlyoutSubItem>()) {
                text += (sub.IsEnabled() ? L"" : L"!") + std::wstring(sub.Text()) + L"[" + described(sub.Items()) + L"]";
            } else if (auto item = entry.try_as<controls::MenuFlyoutItem>()) {
                text += (item.IsEnabled() ? L"" : L"!") + std::wstring(item.Text());
            }
        }
        return text;
    }

    /// The item at `index` among the entries' items, submenus' included, in the order they stand; null past the last.
    controls::MenuFlyoutItem item(Entries const &entries, int32_t &index) {
        for (auto const &entry : entries) {
            if (auto sub = entry.try_as<controls::MenuFlyoutSubItem>()) {
                if (auto found = item(sub.Items(), index)) return found;
            } else if (auto each = entry.try_as<controls::MenuFlyoutItem>()) {
                if (index-- == 0) return each;
            }
        }
        return nullptr;
    }

    /// The menu an element offers: a button's flyout, which it opens, else its context menu.
    controls::MenuFlyout offered(xaml::UIElement const &element) {
        if (auto split = element.try_as<controls::SplitButton>()) {
            if (auto flyout = split.Flyout().try_as<controls::MenuFlyout>()) return flyout;
        } else if (auto button = element.try_as<controls::Button>()) {
            if (auto flyout = button.Flyout().try_as<controls::MenuFlyout>()) return flyout;
        }
        return element.ContextFlyout().try_as<controls::MenuFlyout>();
    }

    /// The control of a bar's action at `place` - its button, or the split or drop-down button its container holds -
    /// at either edge or behind "more"; null for none.
    xaml::FrameworkElement actionButton(ActionEdges const &edges, int32_t place) {
        for (auto const &commands :
             {edges.leading.PrimaryCommands(), edges.trailing.PrimaryCommands(), edges.trailing.SecondaryCommands()})
            for (auto const &command : commands) {
                if (auto contained = command.try_as<controls::AppBarElementContainer>()) {
                    // An action standing alone by its container's place; one on a capsule by its own.
                    if (winrt::unbox_value_or<int32_t>(contained.Tag(), -1) == place)
                        return contained.Content().as<xaml::FrameworkElement>();
                    for (auto const &control : composedActions(contained))
                        if (winrt::unbox_value_or<int32_t>(control.Tag(), -1) == place) return control;
                }
                if (auto button = command.try_as<controls::AppBarButton>();
                    button && winrt::unbox_value_or<int32_t>(button.Tag(), -1) == place)
                    return button;
            }
        return nullptr;
    }

    /// The entries of each menu an element offers: its button's or context menu's, or each of a bar's menus.
    std::vector<Entries> menus(xaml::UIElement const &element) {
        std::vector<Entries> found;
        if (auto bar = element.try_as<controls::MenuBar>()) {
            for (auto const &menu : bar.Items()) found.push_back(menu.Items());
        } else if (auto flyout = offered(element)) {
            found.push_back(flyout.Items());
            // A button's context menu stands beside its flyout, its items numbered after the flyout's.
            if (auto context = element.ContextFlyout().try_as<controls::MenuFlyout>(); context && context != flyout)
                found.push_back(context.Items());
        }
        return found;
    }
}

extern "C" void stateui_winui_set_context_menu(
    StateUIObjectRef handle, int64_t view, void *snapshot, int32_t const *kinds, char const *const *titles, bool const *enabled,
    char const *const *identifiers, char const *const *icons, bool const *destructive, int32_t const *keys,
    int32_t const *modifiers, bool const *givesWay, int32_t count
) {
    try {
        auto element = as<xaml::UIElement>(handle);
        if (count == 0) {
            element.ContextFlyout(nullptr);
        } else {
            controls::MenuFlyout flyout;
            Writer writer{view, nullptr, {flyout.Items()}, menuActions(snapshot)};
            writer.showsShortcutsOnly = true;
            for (int32_t index = 0; index < count; ++index) {
                writer.write(kinds[index], titles[index], enabled[index], identifiers[index], icons[index],
                             destructive[index], keys[index], modifiers[index], givesWay[index]);
            }
            element.ContextFlyout(flyout);
        }
        holdHitArea(element, view);
    } catch (...) {
        report("giving a view its context menu");
    }
}

extern "C" void stateui_winui_button_set_menu(
    StateUIObjectRef handle, int64_t view, void *snapshot, int32_t const *kinds, char const *const *titles, bool const *enabled,
    char const *const *identifiers, char const *const *icons, bool const *destructive, int32_t const *keys,
    int32_t const *modifiers, bool const *givesWay, int32_t count
) {
    try {
        controls::MenuFlyout flyout;
        auto element = as<IInspectable>(handle);
        Writer writer{view, nullptr, {flyout.Items()}, menuActions(snapshot)};
        for (int32_t index = 0; index < count; ++index) {
            writer.write(kinds[index], titles[index], enabled[index], identifiers[index], icons[index],
                         destructive[index], keys[index], modifiers[index], givesWay[index]);
        }
        if (auto split = element.try_as<controls::SplitButton>()) split.Flyout(flyout);
        else if (auto button = element.try_as<controls::Button>()) button.Flyout(flyout);
    } catch (...) {
        report("giving a button its menu");
    }
}

extern "C" void stateui_winui_title_bar_set_action_menu(
    StateUIObjectRef handle, int32_t place, bool longPress, void *snapshot, int32_t const *kinds, char const *const *titles,
    bool const *enabled, char const *const *identifiers, char const *const *icons, bool const *destructive,
    int32_t const *keys, int32_t const *modifiers, bool const *givesWay, int32_t count
) {
    try {
        auto bar = borrow<controls::TitleBar>(handle);
        setActionMenu(actionEdges(bar), winrt::unbox_value<int64_t>(bar.Tag()), place, longPress, snapshot, kinds, titles,
                      enabled, identifiers, icons, destructive, keys, modifiers, givesWay, count);
    } catch (...) {
        report("giving a bar's action its menu");
    }
}

void stateui::setActionMenu(
    ActionEdges const &edges, int64_t view, int32_t place, bool longPress, void *snapshot, int32_t const *kinds,
    char const *const *titles, bool const *enabled, char const *const *identifiers, char const *const *icons,
    bool const *destructive, int32_t const *keys, int32_t const *modifiers, bool const *givesWay, int32_t count
) {
    auto button = actionButton(edges, place);
    if (!button) return;
    controls::MenuFlyout flyout;
    Writer writer{view, nullptr, {flyout.Items()}, menuActions(snapshot)};
    for (int32_t index = 0; index < count; ++index) {
        writer.write(kinds[index], titles[index], enabled[index], identifiers[index], icons[index],
                     destructive[index], keys[index], modifiers[index], givesWay[index]);
    }
    // A split button's arrow opens it; on a long press, it is the button's context menu - press and hold, or the mouse's other
    // button - as a long-press button's; else the button's click opens it.
    if (auto split = button.try_as<controls::SplitButton>()) split.Flyout(flyout);
    else if (longPress) button.ContextFlyout(flyout);
    else button.as<controls::Button>().Flyout(flyout);
}

namespace {
    /// The menu of the action at `place` on `edges`, as `stateui_winui_menus` writes one, in UTF-8; the length it needs.
    int32_t actionMenu(ActionEdges const &edges, int32_t place, char *utf8, int32_t capacity) {
        auto button = actionButton(edges, place);
        auto flyout = button ? offered(button) : nullptr;
        auto bytes = winrt::to_string(flyout ? described(flyout.Items()) : std::wstring());
        if (utf8 && capacity > 0) {
            auto size = std::min<size_t>(bytes.size(), static_cast<size_t>(capacity - 1));
            std::memcpy(utf8, bytes.data(), size);
            utf8[size] = 0;
        }
        return static_cast<int32_t>(bytes.size());
    }

    /// Chooses the item at `index` of the menu of the action at `place` on `edges`, as assistive technology does.
    void chooseInActionMenu(ActionEdges const &edges, int32_t place, int32_t index) {
        auto button = actionButton(edges, place);
        auto flyout = button ? offered(button) : nullptr;
        if (!flyout) return;
        if (auto chosen = item(flyout.Items(), index)) {
            if (auto invoke = pattern<provider::IInvokeProvider>(chosen, PatternInterface::Invoke)) invoke.Invoke();
            else pattern<provider::IToggleProvider>(chosen, PatternInterface::Toggle).Toggle();
        }
    }
}

extern "C" int32_t stateui_winui_title_bar_action_menu(StateUIObjectRef handle, int32_t place, char *utf8, int32_t capacity) {
    try {
        return actionMenu(actionEdges(borrow<controls::TitleBar>(handle)), place, utf8, capacity);
    } catch (...) {
        report("reading a bar's action's menu");
        return 0;
    }
}

extern "C" int32_t stateui_winui_bottom_toolbar_action_menu(StateUIObjectRef handle, int32_t place, char *utf8, int32_t capacity) {
    try {
        return actionMenu(footActionEdges(borrow<controls::Grid>(handle)), place, utf8, capacity);
    } catch (...) {
        report("reading a bottom toolbar's action's menu");
        return 0;
    }
}

extern "C" void stateui_winui_title_bar_action_menu_choose(StateUIObjectRef handle, int32_t place, int32_t index) {
    try {
        chooseInActionMenu(actionEdges(borrow<controls::TitleBar>(handle)), place, index);
    } catch (...) {
        report("choosing in a bar's action's menu");
    }
}

extern "C" void stateui_winui_bottom_toolbar_action_menu_choose(StateUIObjectRef handle, int32_t place, int32_t index) {
    try {
        chooseInActionMenu(footActionEdges(borrow<controls::Grid>(handle)), place, index);
    } catch (...) {
        report("choosing in a bottom toolbar's action's menu");
    }
}

extern "C" bool stateui_winui_bar_action_press(StateUIObjectRef handle, int32_t place) {
    try {
        auto object = as<IInspectable>(handle);
        auto bar = object.try_as<controls::TitleBar>();
        auto button = actionButton(bar ? actionEdges(bar) : footActionEdges(object.as<controls::Grid>()), place);
        if (!button) return false;
        if (auto invoke = pattern<provider::IInvokeProvider>(button, PatternInterface::Invoke)) invoke.Invoke();
        else pattern<provider::IToggleProvider>(button, PatternInterface::Toggle).Toggle();
        return true;
    } catch (...) {
        report("pressing a bar's action");
        return false;
    }
}

extern "C" int32_t stateui_winui_bar_action_checked(StateUIObjectRef handle, int32_t place) {
    try {
        auto object = as<IInspectable>(handle);
        auto bar = object.try_as<controls::TitleBar>();
        auto button = actionButton(bar ? actionEdges(bar) : footActionEdges(object.as<controls::Grid>()), place);
        auto toggle = button ? button.try_as<controls::Primitives::ToggleButton>() : nullptr;
        if (!toggle) return -1;
        return toggle.IsChecked() && toggle.IsChecked().Value() ? 1 : 0;
    } catch (...) {
        report("reading a bar's setting");
        return -1;
    }
}

extern "C" StateUIObjectRef stateui_winui_menu_bar_make(int64_t) {
    try {
        return detach(controls::MenuBar());
    } catch (...) {
        report("making a menu bar");
        return nullptr;
    }
}

extern "C" void stateui_winui_menu_bar_set(
    StateUIObjectRef handle, int64_t view, void *snapshot, int32_t const *kinds, char const *const *titles, bool const *enabled,
    char const *const *identifiers, char const *const *icons, bool const *destructive, int32_t const *keys,
    int32_t const *modifiers, bool const *givesWay, int32_t count
) {
    try {
        auto bar = borrow<controls::MenuBar>(handle);
        bar.Items().Clear();
        Writer writer{view, bar, {}, menuActions(snapshot)};
        for (int32_t index = 0; index < count; ++index) {
            writer.write(kinds[index], titles[index], enabled[index], identifiers[index], icons[index],
                         destructive[index], keys[index], modifiers[index], givesWay[index]);
        }
    } catch (...) {
        report("writing a menu bar");
    }
}

extern "C" int32_t stateui_winui_menus(StateUIObjectRef handle, char *utf8, int32_t capacity) {
    try {
        auto element = as<xaml::UIElement>(handle);
        std::wstring text;
        if (auto bar = element.try_as<controls::MenuBar>()) {
            for (auto const &menu : bar.Items()) {
                if (!text.empty()) text += L";";
                text += (menu.IsEnabled() ? L"" : L"!") + std::wstring(menu.Title()) + L"[" + described(menu.Items()) + L"]";
            }
        } else if (auto flyout = offered(element)) {
            text = described(flyout.Items());
        }
        auto bytes = winrt::to_string(text);
        if (utf8 && capacity > 0) {
            auto size = std::min<size_t>(bytes.size(), static_cast<size_t>(capacity - 1));
            std::memcpy(utf8, bytes.data(), size);
            utf8[size] = 0;
        }
        return static_cast<int32_t>(bytes.size());
    } catch (...) {
        report("reading a view's menus");
        return 0;
    }
}

extern "C" int32_t stateui_winui_context_menu(StateUIObjectRef handle, char *utf8, int32_t capacity) {
    try {
        auto flyout = as<xaml::UIElement>(handle).ContextFlyout().try_as<controls::MenuFlyout>();
        auto bytes = winrt::to_string(flyout ? described(flyout.Items()) : std::wstring());
        if (utf8 && capacity > 0) {
            auto size = std::min<size_t>(bytes.size(), static_cast<size_t>(capacity - 1));
            std::memcpy(utf8, bytes.data(), size);
            utf8[size] = 0;
        }
        return static_cast<int32_t>(bytes.size());
    } catch (...) {
        report("reading a view's context menu");
        return 0;
    }
}

namespace {
    /// The menu a test opened last: held weakly, an open flyout holding itself.
    winrt::weak_ref<controls::MenuFlyout> opened;
}

extern "C" bool stateui_winui_menu_open(StateUIObjectRef handle) {
    try {
        auto element = as<xaml::FrameworkElement>(handle);
        auto flyout = offered(element);
        if (!flyout) return false;
        flyout.ShowAt(element);
        opened = winrt::make_weak(flyout);
        return true;
    } catch (...) {
        report("opening a menu");
        return false;
    }
}

extern "C" int32_t stateui_winui_menu_shown(char *utf8, int32_t capacity) {
    try {
        auto flyout = opened.get();
        if (!flyout || !flyout.IsOpen()) return -1;
        auto bytes = winrt::to_string(described(flyout.Items()));
        if (utf8 && capacity > 0) {
            auto size = std::min<size_t>(bytes.size(), static_cast<size_t>(capacity - 1));
            std::memcpy(utf8, bytes.data(), size);
            utf8[size] = 0;
        }
        return static_cast<int32_t>(bytes.size());
    } catch (...) {
        report("reading the menu shown");
        return -1;
    }
}

extern "C" void stateui_winui_menus_choose(StateUIObjectRef handle, int32_t index) {
    try {
        for (auto const &entries : menus(as<xaml::UIElement>(handle))) {
            if (auto chosen = item(entries, index)) {
                // A checked item's peer offers toggling, as assistive technology chooses it, and no invoking.
                if (auto invoke = pattern<provider::IInvokeProvider>(chosen, PatternInterface::Invoke)) invoke.Invoke();
                else pattern<provider::IToggleProvider>(chosen, PatternInterface::Toggle).Toggle();
                return;
            }
        }
    } catch (...) {
        report("choosing in a view's menus");
    }
}

extern "C" StateUIObjectRef stateui_winui_menus_item(StateUIObjectRef handle, int32_t index) {
    try {
        for (auto const &entries : menus(as<xaml::UIElement>(handle))) {
            if (auto held = item(entries, index)) return detach(held);
        }
    } catch (...) {
        report("holding an item of a view's menus");
    }
    return nullptr;
}

extern "C" void stateui_winui_menus_choose_item(StateUIObjectRef handle) {
    try {
        auto chosen = as<controls::MenuFlyoutItem>(handle);
        if (auto invoke = pattern<provider::IInvokeProvider>(chosen, PatternInterface::Invoke)) invoke.Invoke();
        else pattern<provider::IToggleProvider>(chosen, PatternInterface::Toggle).Toggle();
    } catch (...) {
        report("choosing a held item of a menu");
    }
}

extern "C" int32_t stateui_winui_menus_items(StateUIObjectRef handle, char const *what, char *utf8, int32_t capacity) {
    try {
        std::string_view asked(what ? what : "");
        std::wstring text;
        bool first = true;
        std::function<void(Entries const &)> each = [&](Entries const &entries) {
            for (auto const &entry : entries) {
                if (auto sub = entry.try_as<controls::MenuFlyoutSubItem>()) {
                    // A submenu's own picture, asked of the submenus alone, in the order they stand.
                    if (asked == "submenuIcon") {
                        if (!first) text += L";";
                        first = false;
                        text += iconFile(sub.Icon());
                    }
                    each(sub.Items());
                } else if (auto item = entry.try_as<controls::MenuFlyoutItem>(); item && asked != "submenuIcon") {
                    if (!first) text += L";";
                    first = false;
                    if (asked == "identifier")
                        text += std::wstring(xaml::Automation::AutomationProperties::GetAutomationId(item));
                    else if (asked == "icon") text += iconFile(item.Icon());
                    else if (asked == "destructive")
                        text += isDestructive(item, L"MenuFlyoutItemForeground") ? L"1" : L"0";
                    else if (asked == "checked") {
                        auto toggle = item.try_as<controls::ToggleMenuFlyoutItem>();
                        text += toggle && toggle.IsChecked() ? L"1" : L"0";
                    } else if (asked == "shortcut" && item.KeyboardAccelerators().Size() > 0) {
                        auto held = item.KeyboardAccelerators().GetAt(0);
                        text += std::to_wstring(static_cast<int32_t>(held.Key())) + L","
                            + std::to_wstring(static_cast<int32_t>(held.Modifiers()));
                    }
                }
            }
        };
        for (auto const &entries : menus(as<xaml::UIElement>(handle))) each(entries);
        auto bytes = winrt::to_string(text);
        if (utf8 && capacity > 0) {
            auto size = std::min<size_t>(bytes.size(), static_cast<size_t>(capacity - 1));
            std::memcpy(utf8, bytes.data(), size);
            utf8[size] = 0;
        }
        return static_cast<int32_t>(bytes.size());
    } catch (...) {
        report("reading a view's menus' items");
        return 0;
    }
}
