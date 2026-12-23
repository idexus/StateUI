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

    /// A SelectorBar standing by itself over what it covers: on the theme's acrylic, edged and rounded as a flyout.
    controls::SelectorBar floatingBar() {
        return xaml::Markup::XamlReader::Load(
            L"<SelectorBar xmlns=\"http://schemas.microsoft.com/winfx/2006/xaml/presentation\""
            L" Background=\"{ThemeResource AcrylicInAppFillColorDefaultBrush}\""
            L" BorderBrush=\"{ThemeResource SurfaceStrokeColorFlyoutBrush}\" BorderThickness=\"1\""
            L" CornerRadius=\"{ThemeResource OverlayCornerRadius}\" Padding=\"4,0,4,0\"/>").as<controls::SelectorBar>();
    }

    /// The words of an option holding `content`, its picture and its words in a row; null for one of words alone.
    controls::TextBlock wordsOf(controls::StackPanel const &content) {
        return content.Children().GetAt(content.Children().Size() - 1).as<controls::TextBlock>();
    }

    /// An item of a list or a group of radio buttons showing `icon` before `words` - out of sight unless `says`, or
    /// where there is no icon, naming it all the same. Its content stands in its tag too: a closed ComboBox takes the
    /// selected item's content onto itself.
    template <typename Item>
    Item picturedItem(char const *words, bool says, char const *icon) {
        controls::StackPanel content;
        content.Orientation(controls::Orientation::Horizontal);
        content.Spacing(8);
        auto picture = choiceIcon(icon);
        if (picture) content.Children().Append(picture);
        controls::TextBlock label;
        label.Text(text(words));
        label.VerticalAlignment(xaml::VerticalAlignment::Center);
        auto shown = says || !picture;
        label.Visibility(shown ? xaml::Visibility::Visible : xaml::Visibility::Collapsed);
        content.Children().Append(label);
        content.Tag(winrt::box_value(shown));
        Item item;
        item.Content(content);
        item.Tag(content);
        xaml::Automation::AutomationProperties::SetName(item, text(words));
        return item;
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
                callbacks.chosen(view, sender.as<controls::RadioButtons>().SelectedIndex());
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
    StateUIObjectRef handle, char const *const *options, bool const *saysWords, char const *const *icons, int32_t count
) {
    try {
        auto object = choicesOf(handle);
        if (auto bar = object.try_as<controls::SelectorBar>()) return showChoices(bar, options, saysWords, icons, count);
        auto radios = object.try_as<controls::RadioButtons>();
        auto items = radios ? radios.Items() : object.as<controls::ComboBox>().Items();
        items.Clear();
        // Options of words alone are WinUI's own items, which a ComboBox finds by the letters the user types.
        auto pictured = std::any_of(icons, icons + count, [](char const *icon) { return *icon != 0; });
        for (int32_t index = 0; index < count; ++index) {
            if (!pictured) items.Append(winrt::box_value(text(options[index])));
            else if (radios) items.Append(picturedItem<controls::RadioButton>(options[index], saysWords[index], icons[index]));
            else items.Append(picturedItem<controls::ComboBoxItem>(options[index], saysWords[index], icons[index]));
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
            if (writeSelected) radios.SelectedIndex(selected >= 0 && selected < count ? selected : -1);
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
        if (auto radios = object.try_as<controls::RadioButtons>()) return radios.SelectedIndex();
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
        winrt::hstring words, name;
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
                words = winrt::unbox_value_or<winrt::hstring>(item, L"");
            } else {
                icon = content.Children().GetAt(0).try_as<controls::IconElement>();
                name = wordsOf(content).Text();
                if (wordsOf(content).Visibility() == xaml::Visibility::Visible) words = name;
            }
        }
        if (what == "icon") return winrt::hstring(iconFile(icon));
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
