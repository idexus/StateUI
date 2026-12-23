// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A picker: WinUI's ComboBox, its choices, the one selected - told through
// `chosen` - its placeholder while none is, and its list opening and closing,
// told through `presented`.
// Design: docs/design/platforms/winui/controls.md#a-picker

#include "Automation.h"

#include <algorithm>
#include <cstring>
#include <string>
#include <string_view>

#include <winrt/Microsoft.UI.Dispatching.h>
#include <winrt/Microsoft.UI.Xaml.Markup.h>
#include <winrt/Windows.UI.Xaml.Interop.h>

using namespace stateui;

namespace {
    /// The object a picker's handle holds, whichever control its presentation made.
    IInspectable choicesOf(StateUIObjectRef handle) {
        IInspectable object{nullptr};
        winrt::copy_from_abi(object, handle);
        return object;
    }

    /// The place of a segment row's selected item; -1 for none.
    int32_t selectedSegment(controls::SelectorBar const &bar) {
        uint32_t index = 0;
        return bar.SelectedItem() && bar.Items().IndexOf(bar.SelectedItem(), index) ? static_cast<int32_t>(index) : -1;
    }

    /// The place of the radio button that shows itself checked, -1 for none; the one the group is to check while it stands in
    /// no window.
    int32_t checkedButton(controls::RadioButtons const &radios) {
        if (!radios.IsLoaded()) return radios.SelectedIndex();
        for (uint32_t index = 0; index < radios.Items().Size(); ++index) {
            auto button = radios.ContainerFromIndex(static_cast<int32_t>(index)).try_as<controls::RadioButton>();
            if (!button) continue;
            if (auto checked = button.IsChecked(); checked && checked.Value()) return static_cast<int32_t>(index);
        }
        return -1;
    }

    /// A SelectorBar standing by itself over what it covers: on the theme's acrylic, edged and rounded as a flyout.
    controls::SelectorBar floatingBar() {
        return xaml::Markup::XamlReader::Load(
            L"<SelectorBar xmlns=\"http://schemas.microsoft.com/winfx/2006/xaml/presentation\""
            L" Background=\"{ThemeResource AcrylicInAppFillColorDefaultBrush}\""
            L" BorderBrush=\"{ThemeResource SurfaceStrokeColorFlyoutBrush}\" BorderThickness=\"1\""
            L" CornerRadius=\"{ThemeResource OverlayCornerRadius}\" Padding=\"4,0,4,0\"/>").as<controls::SelectorBar>();
    }

    /// The words of an option holding `content`, its picture and its words.
    controls::TextBlock wordsOf(controls::StackPanel const &content) {
        for (auto const &part : content.Children()) if (auto words = part.try_as<controls::TextBlock>()) return words;
        return nullptr;
    }

    /// The picture of an option holding `content`; null for none.
    controls::IconElement iconOf(controls::StackPanel const &content) {
        for (auto const &part : content.Children()) if (auto icon = part.try_as<controls::IconElement>()) return icon;
        return nullptr;
    }

    /// Has `item`, a list's or a radio button, show `icon` on `side` of `words` (StateUI's IconSide) - those out of sight
    /// unless `says`, or where there is no icon, naming it all the same. Its content stands in its tag too: a closed ComboBox
    /// takes the selected item's content onto itself.
    void showPictured(controls::ContentControl const &item, char const *words, bool says, char const *icon, int32_t side) {
        auto beside = side == 0 || side == 2;
        controls::StackPanel content;
        content.Orientation(beside ? controls::Orientation::Horizontal : controls::Orientation::Vertical);
        content.Spacing(beside ? 8 : 2);
        // Where words alone start: a field gives its content the whole of its width.
        content.HorizontalAlignment(xaml::HorizontalAlignment::Left);
        controls::TextBlock label;
        label.Text(text(words));
        label.VerticalAlignment(xaml::VerticalAlignment::Center);
        label.HorizontalAlignment(xaml::HorizontalAlignment::Center);
        auto picture = choiceIcon(icon);
        if (picture) picture.HorizontalAlignment(xaml::HorizontalAlignment::Center);
        auto shown = says || !picture;
        label.Visibility(shown ? xaml::Visibility::Visible : xaml::Visibility::Collapsed);
        auto first = side == 0 || side == 1;
        if (picture && first) content.Children().Append(picture);
        content.Children().Append(label);
        if (picture && !first) content.Children().Append(picture);
        content.Tag(winrt::box_value(shown));
        item.Content(content);
        item.Tag(content);
        xaml::Automation::AutomationProperties::SetName(item, text(words));
    }

    /// Has `item` show `words` alone, as WinUI does.
    void showWords(controls::ContentControl const &item, char const *words) {
        item.Content(winrt::box_value(text(words)));
        item.ClearValue(xaml::FrameworkElement::TagProperty());
        item.ClearValue(xaml::Automation::AutomationProperties::NameProperty());
    }

    /// Checks the button of the selection written while the group told another: `RadioButtons` keeps such a write as its
    /// number alone, the button the user pressed checked still. Told the shown one first, it takes the written as a change.
    /// Design: docs/design/platforms/winui/controls.md#a-pickers-segments-and-radio-buttons
    void showSelection(controls::RadioButtons const &radios) {
        auto shown = checkedButton(radios), wanted = radios.SelectedIndex();
        if (shown == wanted) return;
        radios.SelectedIndex(shown);
        radios.SelectedIndex(wanted);
    }

    /// The content of `item`, one of `picturedItem`'s; null for one of words alone.
    controls::StackPanel contentOf(IInspectable const &item) {
        auto element = item.try_as<xaml::FrameworkElement>();
        return element ? element.Tag().try_as<controls::StackPanel>() : nullptr;
    }

    /// Shows every row's words while the list is open, and what the field shows of each once it is closed: a list is read.
    void readAsAList(controls::ComboBox const &box, bool open) {
        for (auto const &item : box.Items()) {
            auto content = contentOf(item);
            if (!content) continue;
            auto shown = open || winrt::unbox_value<bool>(content.Tag());
            wordsOf(content).Visibility(shown ? xaml::Visibility::Visible : xaml::Visibility::Collapsed);
        }
    }
}

void stateui::showChoices(
    controls::SelectorBar const &bar, char const *const *words, bool const *saysWords, char const *const *icons, int32_t count
) {
    auto items = bar.Items();
    while (static_cast<int32_t>(items.Size()) > count) items.RemoveAtEnd();
    for (int32_t index = 0; index < count; ++index) {
        if (index >= static_cast<int32_t>(items.Size())) items.Append(controls::SelectorBarItem());
        auto item = items.GetAt(index);
        if (iconFile(item.Icon()) != pictureName(icons[index])) item.Icon(choiceIcon(icons[index]));
        auto name = text(words[index]);
        auto shown = saysWords[index] || !item.Icon() ? name : winrt::hstring();
        if (item.Text() != shown) item.Text(shown);
        if (shown == name) item.ClearValue(xaml::Automation::AutomationProperties::NameProperty());
        else xaml::Automation::AutomationProperties::SetName(item, name);
    }
}

extern "C" StateUIObjectRef stateui_winui_picker_make(int64_t view, int32_t kind) {
    try {
        auto presentation = static_cast<StateUIPickerKind>(kind);
        if (presentation == StateUIPickerKindSegmented || presentation == StateUIPickerKindTabBar) {
            auto bar = presentation == StateUIPickerKindTabBar ? floatingBar() : controls::SelectorBar();
            bar.SelectionChanged(guarded("handling SelectionChanged",
                [view](controls::SelectorBar const &sender, controls::SelectorBarSelectionChangedEventArgs const &) {
                callbacks.chosen(view, selectedSegment(sender));
            }));
            return detach(bar);
        }
        if (presentation == StateUIPickerKindRadio) {
            controls::RadioButtons radios;
            radios.SelectionChanged(guarded("handling SelectionChanged",
                [view](IInspectable const &sender, controls::SelectionChangedEventArgs const &) {
                auto radios = sender.as<controls::RadioButtons>();
                auto told = radios.SelectedIndex();
                callbacks.chosen(view, told);
                if (radios.SelectedIndex() != told) radios.DispatcherQueue().TryEnqueue(guarded("showing a selection written as one was told",
                    [radios] { showSelection(radios); }));
            }));
            return detach(radios);
        }
        controls::ComboBox box;
        box.SelectionChanged(guarded("handling SelectionChanged",
            [view](IInspectable const &sender, controls::SelectionChangedEventArgs const &) {
            callbacks.chosen(view, sender.as<controls::ComboBox>().SelectedIndex());
        }));
        box.DropDownOpened(guarded("handling DropDownOpened",
            [view](IInspectable const &sender, IInspectable const &) {
            readAsAList(sender.as<controls::ComboBox>(), true);
            callbacks.presented(view, true);
        }));
        box.DropDownClosed(guarded("handling DropDownClosed",
            [view](IInspectable const &sender, IInspectable const &) {
            readAsAList(sender.as<controls::ComboBox>(), false);
            callbacks.presented(view, false);
        }));
        return detach(box);
    } catch (...) {
        report("making a picker");
        return nullptr;
    }
}

extern "C" void stateui_winui_picker_set_options(
    StateUIObjectRef handle, char const *const *options, bool const *saysWords, char const *const *icons,
    int32_t const *sides, int32_t count
) {
    try {
        auto object = choicesOf(handle);
        if (auto bar = object.try_as<controls::SelectorBar>()) return showChoices(bar, options, saysWords, icons, count);
        auto pictured = std::any_of(icons, icons + count, [](char const *icon) { return *icon != 0; });
        auto show = [&](controls::ContentControl const &item, int32_t index) {
            if (pictured) showPictured(item, options[index], saysWords[index], icons[index], sides[index]);
            else showWords(item, options[index]);
        };
        if (auto radios = object.try_as<controls::RadioButtons>()) {
            // The buttons stay and say something else: one taken away takes the selection with it once the group is laid out.
            auto items = radios.Items();
            while (static_cast<int32_t>(items.Size()) > count) items.RemoveAtEnd();
            for (int32_t index = 0; index < count; ++index) {
                if (index >= static_cast<int32_t>(items.Size())) items.Append(controls::RadioButton());
                show(items.GetAt(index).as<controls::RadioButton>(), index);
            }
            return;
        }
        auto items = object.as<controls::ComboBox>().Items();
        items.Clear();
        for (int32_t index = 0; index < count; ++index) {
            // Options of words alone are WinUI's own items, which a ComboBox finds by the letters the user types.
            if (!pictured) { items.Append(winrt::box_value(text(options[index]))); continue; }
            controls::ComboBoxItem item;
            show(item, index);
            items.Append(item);
        }
    } catch (...) {
        report("giving a picker its options");
    }
}

extern "C" void stateui_winui_choices_let_go(StateUIObjectRef handle) {
    try {
        // Design: docs/design/platforms/winui/controls.md#a-row-that-left
        if (auto bar = choicesOf(handle).try_as<controls::SelectorBar>()) bar.Items().Clear();
    } catch (...) {
        report("letting go of a row's items");
    }
}

extern "C" void stateui_winui_picker_set(StateUIObjectRef handle, int32_t selected, bool writeSelected, char const *title) {
    try {
        auto object = choicesOf(handle);
        if (auto bar = object.try_as<controls::SelectorBar>()) {
            auto items = bar.Items();
            if (writeSelected) bar.SelectedItem(selected >= 0 && selected < static_cast<int32_t>(items.Size()) ? items.GetAt(selected) : nullptr);
            return;
        }
        if (auto radios = object.try_as<controls::RadioButtons>()) {
            auto count = static_cast<int32_t>(radios.Items().Size());
            if (!writeSelected) return;
            auto place = selected >= 0 && selected < count ? selected : -1;
            radios.SelectedIndex(place);
            // The group checks the buttons it has laid out: one come in this step says itself whether it is the one selected.
            if (!radios.IsLoaded()) return;
            for (int32_t index = 0; index < count; ++index) {
                if (radios.ContainerFromIndex(index)) continue;
                radios.Items().GetAt(index).as<controls::RadioButton>().IsChecked(index == place);
            }
            return;
        }
        auto box = object.as<controls::ComboBox>();
        box.PlaceholderText(text(title));
        auto count = static_cast<int32_t>(box.Items().Size());
        if (writeSelected) box.SelectedIndex(selected >= 0 && selected < count ? selected : -1);
    } catch (...) {
        report("selecting in a picker");
    }
}

extern "C" void stateui_winui_picker_set_alignment(StateUIObjectRef handle, int32_t alignment) {
    try {
        // The option shown and every option in the list stand alike across the picker; segments and radio buttons
        // stand as WinUI stands them.
        auto box = choicesOf(handle).try_as<controls::ComboBox>();
        if (!box) return;
        auto across = xaml::HorizontalAlignment::Left;
        switch (static_cast<StateUITextAlignment>(alignment)) {
        case StateUITextAlignmentStart: across = xaml::HorizontalAlignment::Left; break;
        case StateUITextAlignmentCenter: across = xaml::HorizontalAlignment::Center; break;
        case StateUITextAlignmentEnd: across = xaml::HorizontalAlignment::Right; break;
        }
        box.HorizontalContentAlignment(across);
        xaml::Style items{winrt::xaml_typename<controls::ComboBoxItem>()};
        items.Setters().Append(xaml::Setter(controls::Control::HorizontalContentAlignmentProperty(), winrt::box_value(across)));
        box.ItemContainerStyle(items);
    } catch (...) {
        report("setting a picker's options across it");
    }
}

extern "C" void stateui_winui_picker_set_open(StateUIObjectRef handle, bool open) {
    try {
        if (auto box = choicesOf(handle).try_as<controls::ComboBox>()) box.IsDropDownOpen(open);
    } catch (...) {
        report("opening a picker's list");
    }
}

extern "C" bool stateui_winui_picker_is_open(StateUIObjectRef handle) {
    try {
        auto box = choicesOf(handle).try_as<controls::ComboBox>();
        return box && box.IsDropDownOpen();
    } catch (...) {
        report("reading whether a picker's list shows");
        return false;
    }
}

extern "C" int32_t stateui_winui_picker_selected(StateUIObjectRef handle) {
    try {
        auto object = choicesOf(handle);
        if (auto bar = object.try_as<controls::SelectorBar>()) return selectedSegment(bar);
        if (auto radios = object.try_as<controls::RadioButtons>()) return checkedButton(radios);
        return object.as<controls::ComboBox>().SelectedIndex();
    } catch (...) {
        report("reading a picker's selection");
        return -1;
    }
}

namespace {
    /// How many options the picker holds.
    uint32_t optionCount(StateUIObjectRef handle) {
        auto object = choicesOf(handle);
        if (auto bar = object.try_as<controls::SelectorBar>()) return bar.Items().Size();
        if (auto radios = object.try_as<controls::RadioButtons>()) return radios.Items().Size();
        return object.as<controls::ComboBox>().Items().Size();
    }

    /// What the option at `index`, one of the picker's, holds of `what` (`stateui_winui_picker_option_at`), read where
    /// it stands.
    winrt::hstring optionAt(StateUIObjectRef handle, uint32_t index, std::string_view what) {
        auto object = choicesOf(handle);
        controls::IconElement icon{nullptr};
        winrt::hstring words, name, side, edge;
        if (auto bar = object.try_as<controls::SelectorBar>()) {
            auto item = bar.Items().GetAt(index);
            icon = item.Icon();
            words = item.Text();
            name = xaml::Automation::AutomationProperties::GetName(item);
        } else {
            auto item = object.try_as<controls::RadioButtons>() ? object.as<controls::RadioButtons>().Items().GetAt(index)
                                                                : object.as<controls::ComboBox>().Items().GetAt(index);
            auto content = contentOf(item);
            if (!content) {
                auto button = item.try_as<controls::ContentControl>();
                words = winrt::unbox_value_or<winrt::hstring>(button ? button.Content() : item, L"");
            } else {
                icon = iconOf(content);
                auto beside = content.Orientation() == controls::Orientation::Horizontal;
                auto first = content.Children().GetAt(0).try_as<controls::IconElement>() != nullptr;
                side = winrt::to_hstring(beside ? (first ? 0 : 2) : (first ? 1 : 3));
                if (content.IsLoaded()) {
                    auto corner = content.TransformToVisual(object.as<xaml::UIElement>()).TransformPoint({0, 0});
                    edge = winrt::to_hstring(corner.X + static_cast<float>(content.ActualWidth()));
                }
                name = wordsOf(content).Text();
                if (wordsOf(content).Visibility() == xaml::Visibility::Visible) words = name;
            }
        }
        if (what == "icon") return winrt::hstring(iconFile(icon));
        if (what == "side") return side;
        if (what == "edge") return edge;
        return what == "name" && !name.empty() ? name : words;
    }
}

extern "C" int32_t stateui_winui_picker_option_count(StateUIObjectRef handle) {
    try {
        return static_cast<int32_t>(optionCount(handle));
    } catch (...) {
        report("counting a picker's options");
        return 0;
    }
}

extern "C" int32_t stateui_winui_picker_option_at(
    StateUIObjectRef handle, int32_t index, char const *what, char *utf8, int32_t capacity
) {
    try {
        if (index < 0 || static_cast<uint32_t>(index) >= optionCount(handle)) return 0;
        auto words = winrt::to_string(optionAt(handle, static_cast<uint32_t>(index), what));
        if (utf8 && capacity > 0) {
            auto count = std::min<size_t>(words.size(), static_cast<size_t>(capacity - 1));
            std::memcpy(utf8, words.data(), count);
            utf8[count] = 0;
        }
        return static_cast<int32_t>(words.size());
    } catch (...) {
        report("reading a picker's option");
        return 0;
    }
}

extern "C" void stateui_winui_picker_open_as_user(StateUIObjectRef handle, bool open) {
    try {
        auto box = choicesOf(handle).try_as<controls::ComboBox>();
        if (!box) return;
        auto expanding = pattern<provider::IExpandCollapseProvider>(box, PatternInterface::ExpandCollapse);
        if (open) expanding.Expand();
        else expanding.Collapse();
    } catch (...) {
        report("opening a picker's list as the user");
    }
}

extern "C" void stateui_winui_picker_choose_as_user(StateUIObjectRef handle, int32_t index) {
    try {
        auto object = choicesOf(handle);
        if (auto bar = object.try_as<controls::SelectorBar>()) {
            if (index >= 0 && index < static_cast<int32_t>(bar.Items().Size())) bar.SelectedItem(bar.Items().GetAt(index));
        } else if (auto radios = object.try_as<controls::RadioButtons>()) {
            radios.SelectedIndex(index);
        } else {
            object.as<controls::ComboBox>().SelectedIndex(index);
        }
    } catch (...) {
        report("choosing in a picker as the user");
    }
}
