// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The words the user types: a field on one line, whose Enter submits - a
// PasswordBox while it holds a password; an editor of several lines, whose
// Enter starts a new one; and a search box, WinUI's AutoSuggestBox, whose query
// submits. Each change the user makes is told through `textChanged` as it happens.
// Design: docs/design/platforms/winui/controls.md#a-field-and-its-words

#include "Automation.h"

#include <algorithm>
#include <cstring>
#include <unordered_set>
#include <vector>

#include <winrt/Windows.System.h>
#include <winrt/Windows.UI.h>
#include <winrt/Microsoft.UI.Xaml.Media.h>
#include <winrt/Windows.UI.Xaml.Interop.h>

using namespace stateui;
namespace media = winrt::Microsoft::UI::Xaml::Media;

namespace {
    /// The views whose box an input method is composing in now.
    std::unordered_set<int64_t> composing;

    /// Tells the view `view` of each change of the box's words, and whether an input method is composing them - told
    /// again as it commits them. TextChanging, not TextChanged: it is raised in the write that makes it, so a
    /// program's write is known as one, where TextChanged comes later.
    void hearWords(controls::TextBox const &box, int64_t view) {
        box.TextChanging(guarded("handling TextChanging",
            [view](controls::TextBox const &sender, controls::TextBoxTextChangingEventArgs const &args) {
            if (!args.IsContentChanging()) return;
            auto bytes = winrt::to_string(sender.Text());
            callbacks.textChanged(view, bytes.c_str(), composing.count(view) > 0);
        }));
        box.SelectionChanged(guarded("handling SelectionChanged",
            [view](IInspectable const &sender, xaml::RoutedEventArgs const &) {
            auto box = sender.as<controls::TextBox>();
            callbacks.selectionChanged(view, box.SelectionStart(), box.SelectionLength(), composing.count(view) > 0);
        }));
        box.TextCompositionStarted(guarded("handling TextCompositionStarted",
            [view](controls::TextBox const &, controls::TextCompositionStartedEventArgs const &) { composing.insert(view); }));
        box.TextCompositionEnded(guarded("handling TextCompositionEnded",
            [view](controls::TextBox const &sender, controls::TextCompositionEndedEventArgs const &) {
            composing.erase(view);
            auto bytes = winrt::to_string(sender.Text());
            callbacks.textChanged(view, bytes.c_str(), false);
        }));
    }

    /// The words across a text box for StateUI's `TextAlignment`: centered, at the end, or at the start.
    xaml::TextAlignment across(int32_t alignment) {
        switch (static_cast<StateUITextAlignment>(alignment)) {
        case StateUITextAlignmentStart: return xaml::TextAlignment::Left;
        case StateUITextAlignmentCenter: return xaml::TextAlignment::Center;
        case StateUITextAlignmentEnd: return xaml::TextAlignment::Right;
        }
        return xaml::TextAlignment::Left;
    }

    media::SolidColorBrush brush(uint32_t argb) {
        return media::SolidColorBrush(winrt::Windows::UI::Color{
            static_cast<uint8_t>(argb >> 24), static_cast<uint8_t>(argb >> 16), static_cast<uint8_t>(argb >> 8),
            static_cast<uint8_t>(argb)});
    }

    /// The theme resources a text box's template reads its placeholder's color from - at rest, under the pointer,
    /// focused and disabled.
    constexpr wchar_t const *placeholderResources[] = {
        L"TextControlPlaceholderForeground", L"TextControlPlaceholderForegroundPointerOver",
        L"TextControlPlaceholderForegroundFocused", L"TextControlPlaceholderForegroundDisabled"};

    /// The case a text box puts typed letters in for StateUI's `TextCase`: upper, lower, or as typed.
    controls::CharacterCasing casing(int32_t textCase) {
        switch (static_cast<StateUITextCase>(textCase)) {
        case StateUITextCaseUppercase: return controls::CharacterCasing::Upper;
        case StateUITextCaseLowercase: return controls::CharacterCasing::Lower;
        case StateUITextCaseNone: return controls::CharacterCasing::Normal;
        }
        return controls::CharacterCasing::Normal;
    }

    /// Tells the view `view` that Enter was pressed in `field`.
    void hearEnter(controls::Control const &field, int64_t view) {
        field.KeyDown(guarded("handling KeyDown",
            [view](IInspectable const &, xaml::Input::KeyRoutedEventArgs const &args) {
            if (args.Key() == winrt::Windows::System::VirtualKey::Enter) callbacks.submitted(view);
        }));
    }

    /// The only scopes a password box takes: digits for the number scope (4), a password's otherwise.
    xaml::Input::InputScope passwordScope(int32_t number) {
        xaml::Input::InputScope scope;
        xaml::Input::InputScopeName name;
        name.NameValue(number == 4 ? xaml::Input::InputScopeNameValue::NumericPin
                                   : xaml::Input::InputScopeNameValue::Password);
        scope.Names().Append(name);
        return scope;
    }

    /// The text box a field or an editor is, or the one a search box's template holds; null before it stands, and
    /// for a password box.
    controls::TextBox boxOf(StateUIObjectRef handle) {
        auto control = as<IInspectable>(handle);
        if (auto search = control.try_as<controls::AutoSuggestBox>()) return first<controls::TextBox>(search);
        return control.try_as<controls::TextBox>();
    }
}

extern "C" StateUIObjectRef stateui_winui_field_make(int64_t view) {
    try {
        controls::TextBox field;
        hearWords(field, view);
        hearEnter(field, view);
        return detach(field);
    } catch (...) {
        report("making a field");
        return nullptr;
    }
}

extern "C" StateUIObjectRef stateui_winui_password_make(int64_t view) {
    try {
        controls::PasswordBox field;
        // PasswordChanging, as a text box's TextChanging: raised in the write that makes it.
        field.PasswordChanging(guarded("handling PasswordChanging", [view](controls::PasswordBox const &sender,
                                      controls::PasswordBoxPasswordChangingEventArgs const &args) {
            if (!args.IsContentChanging()) return;
            auto bytes = winrt::to_string(sender.Password());
            callbacks.textChanged(view, bytes.c_str(), false);
        }));
        hearEnter(field, view);
        return detach(field);
    } catch (...) {
        report("making a password field");
        return nullptr;
    }
}

extern "C" StateUIObjectRef stateui_winui_editor_make(int64_t view) {
    try {
        controls::TextBox editor;
        editor.AcceptsReturn(true);
        editor.TextWrapping(xaml::TextWrapping::Wrap);
        controls::ScrollViewer::SetVerticalScrollBarVisibility(editor, controls::ScrollBarVisibility::Auto);
        hearWords(editor, view);
        return detach(editor);
    } catch (...) {
        report("making an editor");
        return nullptr;
    }
}

extern "C" StateUIObjectRef stateui_winui_editor_line_make(void) {
    try {
        controls::TextBox line;
        line.AcceptsReturn(true);
        line.TextWrapping(xaml::TextWrapping::Wrap);
        // Off the tree a box takes no style of its own: it is given WinUI's, by its public key.
        // Design: docs/design/platforms/winui/controls.md#an-editor
        auto resources = xaml::Application::Current().Resources();
        auto key = winrt::box_value(L"DefaultTextBoxStyle");
        if (resources.HasKey(key)) line.Style(resources.Lookup(key).as<xaml::Style>());
        return detach(line);
    } catch (...) {
        report("making an editor's line");
        return nullptr;
    }
}

extern "C" double stateui_winui_editor_line_height(StateUIObjectRef editor, StateUIObjectRef line, double width) {
    try {
        auto words = as<controls::TextBox>(editor);
        auto empty = as<controls::TextBox>(line);
        if (auto root = words.XamlRoot(); root && !empty.XamlRoot()) empty.XamlRoot(root);
        if (auto style = words.Style(); style && empty.Style() != style) empty.Style(style);
        empty.FontFamily(words.FontFamily());
        empty.FontSize(words.FontSize());
        empty.FontWeight(words.FontWeight());
        empty.FontStyle(words.FontStyle());
        empty.FontStretch(words.FontStretch());
        empty.CharacterSpacing(words.CharacterSpacing());
        empty.Padding(words.Padding());
        empty.BorderThickness(words.BorderThickness());
        empty.MinHeight(words.MinHeight());
        empty.ApplyTemplate();
        empty.Measure({static_cast<float>(width), INFINITY});
        return empty.DesiredSize().Height;
    } catch (...) {
        report("measuring an editor's line");
        return 0;
    }
}

extern "C" StateUIObjectRef stateui_winui_search_make(int64_t view, bool onBar) {
    try {
        controls::AutoSuggestBox search;
        if (onBar) {
            search.Tag(winrt::box_value(L"barSearch"));
            nameThemedBrushes(search, {
                {L"TextControlBackgroundFocused", L"{ThemeResource ControlFillColorDefault}"},
            });
        }
        search.QueryIcon(controls::SymbolIcon(controls::Symbol::Find));
        search.TextChanged(guarded("handling TextChanged",
            [view](controls::AutoSuggestBox const &sender, controls::AutoSuggestBoxTextChangedEventArgs const &args) {
            if (args.Reason() != controls::AutoSuggestionBoxTextChangeReason::UserInput) return;
            auto bytes = winrt::to_string(sender.Text());
            callbacks.textChanged(view, bytes.c_str(), false);
        }));
        search.QuerySubmitted(guarded("handling QuerySubmitted",
            [view](controls::AutoSuggestBox const &, controls::AutoSuggestBoxQuerySubmittedEventArgs const &) {
            callbacks.submitted(view);
        }));
        return detach(search);
    } catch (...) {
        report("making a search box");
        return nullptr;
    }
}

extern "C" void stateui_winui_field_set_text(StateUIObjectRef handle, char const *utf8) {
    try {
        auto words = text(utf8);
        auto control = as<IInspectable>(handle);
        if (auto search = control.try_as<controls::AutoSuggestBox>()) {
            if (search.Text() != words) search.Text(words);
            return;
        }
        if (auto password = control.try_as<controls::PasswordBox>()) {
            if (password.Password() != words) password.Password(words);
            return;
        }
        auto field = control.as<controls::TextBox>();
        if (field.Text() == words) return;
        field.Text(words);
        field.Select(static_cast<int32_t>(words.size()), 0);
    } catch (...) {
        report("setting a field's words");
    }
}

extern "C" double stateui_winui_field_words_width(StateUIObjectRef handle, char const *utf8) {
    try {
        auto field = as<controls::Control>(handle);
        controls::TextBlock words;
        words.FontFamily(field.FontFamily());
        words.FontSize(field.FontSize());
        words.FontWeight(field.FontWeight());
        words.FontStyle(field.FontStyle());
        words.Text(text(utf8));
        words.Measure({INFINITY, INFINITY});
        return words.DesiredSize().Width;
    } catch (...) {
        report("measuring a field's words");
        return 0;
    }
}

extern "C" double stateui_winui_field_chrome(StateUIObjectRef handle) {
    try {
        controls::Control box = boxOf(handle);
        if (!box) box = as<controls::Control>(handle);
        auto padding = box.Padding();
        auto border = box.BorderThickness();
        return padding.Left + padding.Right + border.Left + border.Right;
    } catch (...) {
        report("reading a field's padding");
        return 0;
    }
}

extern "C" void stateui_winui_field_set_placeholder(StateUIObjectRef handle, char const *utf8) {
    try {
        auto control = as<IInspectable>(handle);
        if (auto search = control.try_as<controls::AutoSuggestBox>()) search.PlaceholderText(text(utf8));
        else if (auto password = control.try_as<controls::PasswordBox>()) password.PlaceholderText(text(utf8));
        else control.as<controls::TextBox>().PlaceholderText(text(utf8));
    } catch (...) {
        report("setting a field's placeholder");
    }
}

extern "C" void stateui_winui_field_set_behavior(
    StateUIObjectRef handle, bool readOnly, bool spellChecked, bool predicted, int32_t scope
) {
    try {
        // A password box has no read-only state, spell checking or prediction.
        if (auto password = as<IInspectable>(handle).try_as<controls::PasswordBox>()) {
            password.InputScope(passwordScope(scope));
            return;
        }
        auto field = borrow<controls::TextBox>(handle);
        field.IsReadOnly(readOnly);
        field.IsSpellCheckEnabled(spellChecked);
        field.IsTextPredictionEnabled(predicted);
        field.InputScope(inputScope(scope));
    } catch (...) {
        report("setting how a field takes words");
    }
}

extern "C" void stateui_winui_field_set_casing(StateUIObjectRef handle, int32_t textCase) {
    try {
        if (auto field = as<IInspectable>(handle).try_as<controls::TextBox>()) field.CharacterCasing(casing(textCase));
    } catch (...) {
        report("setting the case a field's typing takes");
    }
}

extern "C" void stateui_winui_search_set_box(
    StateUIObjectRef handle, bool readOnly, int32_t textCase, int32_t alignment, bool spellChecked, bool predicted,
    int32_t scope
) {
    try {
        // The box types in the text box its template holds, which takes the style the box gives it: WinUI's own,
        // with the case typing takes, whether it is read only, the words typed across it - its template stands the
        // placeholder at the start whatever the text box says - and how typing is checked, predicted and keyed.
        xaml::Style style{winrt::xaml_typename<controls::TextBox>()};
        auto own = xaml::Application::Current().Resources().TryLookup(winrt::box_value(L"AutoSuggestBoxTextBoxStyle"));
        if (own) style.BasedOn(own.as<xaml::Style>());
        auto setters = style.Setters();
        setters.Append(xaml::Setter(controls::TextBox::CharacterCasingProperty(), winrt::box_value(casing(textCase))));
        setters.Append(xaml::Setter(controls::TextBox::IsReadOnlyProperty(), winrt::box_value(readOnly)));
        setters.Append(xaml::Setter(controls::TextBox::TextAlignmentProperty(), winrt::box_value(across(alignment))));
        setters.Append(xaml::Setter(controls::TextBox::IsSpellCheckEnabledProperty(), winrt::box_value(spellChecked)));
        setters.Append(xaml::Setter(controls::TextBox::IsTextPredictionEnabledProperty(), winrt::box_value(predicted)));
        setters.Append(xaml::Setter(controls::TextBox::InputScopeProperty(), inputScope(scope)));
        borrow<controls::AutoSuggestBox>(handle).TextBoxStyle(style);
    } catch (...) {
        report("setting how a search box takes words");
    }
}

extern "C" void stateui_winui_search_set_placeholder_color(StateUIObjectRef handle, uint32_t argb, bool colored) {
    try {
        // The template reads its placeholder's color from the theme resources, which the box's own name again.
        std::vector<std::pair<std::wstring, xaml::Media::Brush>> brushes;
        for (auto name : placeholderResources)
            brushes.emplace_back(name, colored ? brush(argb) : xaml::Media::Brush{nullptr});
        writeResources(borrow<controls::AutoSuggestBox>(handle), brushes);
    } catch (...) {
        report("coloring a search box's placeholder");
    }
}

extern "C" void stateui_winui_field_set_outline(
    StateUIObjectRef handle, StateUIBrush stroke, double lineWidth, double cornerRadius
) {
    try {
        // A text box, a password box or a search box: a search box's template hands its box what it is given.
        auto control = as<controls::Control>(handle);
        auto outline = lineWidth > 0 ? brush(stroke) : xaml::Media::Brush{nullptr};
        if (outline) {
            control.BorderBrush(outline);
            control.BorderThickness({lineWidth, lineWidth, lineWidth, lineWidth});
        } else if (lineWidth >= 0) {
            // An outline nought wide is none, the template's neither: in every state, a focused field's thicker one too.
            outline = xaml::Media::SolidColorBrush(winrt::Windows::UI::Color{0, 0, 0, 0});
            control.BorderBrush(outline);
            control.BorderThickness({0, 0, 0, 0});
        } else {
            control.ClearValue(controls::Control::BorderBrushProperty());
            control.ClearValue(controls::Control::BorderThicknessProperty());
        }
        // The field's template reads its border from keys of its own in each of its states: the outline stands in all.
        std::vector<std::pair<std::wstring, xaml::Media::Brush>> brushes;
        for (std::wstring state : {L"", L"PointerOver", L"Focused", L"Disabled"})
            brushes.emplace_back(L"TextControlBorderBrush" + state, outline);
        writeResources(control, brushes);
        if (cornerRadius >= 0) control.CornerRadius({cornerRadius, cornerRadius, cornerRadius, cornerRadius});
        else control.ClearValue(controls::Control::CornerRadiusProperty());
    } catch (...) {
        report("outlining a field");
    }
}

extern "C" void stateui_winui_field_set_look(StateUIObjectRef handle, int32_t alignment, uint32_t placeholderArgb, bool placeholderColored) {
    try {
        // A password box has no alignment of its own, and colors its placeholder from the theme resources its
        // template reads.
        if (auto password = as<IInspectable>(handle).try_as<controls::PasswordBox>()) {
            std::vector<std::pair<std::wstring, xaml::Media::Brush>> brushes;
            for (auto name : placeholderResources)
                brushes.emplace_back(name, placeholderColored ? brush(placeholderArgb) : xaml::Media::Brush{nullptr});
            writeResources(password, brushes);
            return;
        }
        auto field = borrow<controls::TextBox>(handle);
        field.TextAlignment(across(alignment));
        if (placeholderColored)
            field.PlaceholderForeground(brush(placeholderArgb));
        else
            field.ClearValue(controls::TextBox::PlaceholderForegroundProperty());
    } catch (...) {
        report("setting a field's look");
    }
}

extern "C" void stateui_winui_field_select(StateUIObjectRef handle, int32_t start, int32_t length) {
    try {
        // A password box puts no caret where it is told.
        auto field = as<IInspectable>(handle).try_as<controls::TextBox>();
        if (!field) return;
        auto size = static_cast<int32_t>(field.Text().size());
        auto from = std::clamp(start, 0, size);
        field.Select(from, std::clamp(length, 0, size - from));
    } catch (...) {
        report("selecting in a field");
    }
}

extern "C" void stateui_winui_field_edit(StateUIObjectRef handle, int32_t command) {
    try {
        if (auto password = as<IInspectable>(handle).try_as<controls::PasswordBox>()) {
            password.Focus(xaml::FocusState::Programmatic);
            // A password box gives none of its words away: no undo, cut or copy.
            if (command == 4) password.PasteFromClipboard();
            if (command == 6) password.SelectAll();
            return;
        }
        auto box = boxOf(handle);
        if (!box) return;
        box.Focus(xaml::FocusState::Programmatic);
        switch (command) {
        case 0: box.Undo(); break;
        case 1: box.Redo(); break;
        case 2: box.CutSelectionToClipboard(); break;
        case 3: box.CopySelectionToClipboard(); break;
        case 4: box.PasteFromClipboard(); break;
        case 5: box.SelectedText(L""); break;
        case 6: box.SelectAll(); break;
        default: break;
        }
    } catch (...) {
        report("doing an Edit menu's entry to a field");
    }
}

extern "C" void stateui_winui_field_type_as_user(StateUIObjectRef handle, char const *utf8) {
    try {
        auto words = text(utf8);
        if (auto password = as<IInspectable>(handle).try_as<controls::PasswordBox>()) {
            if (password.Password() != words) password.Password(words);
            return;
        }
        auto box = boxOf(handle);
        if (!box || box.Text() == words) return;
        box.Focus(xaml::FocusState::Programmatic);
        box.SelectAll();
        box.SelectedText(words);
        box.Select(static_cast<int32_t>(box.Text().size()), 0);
    } catch (...) {
        report("typing into a field as its user");
    }
}

extern "C" void stateui_winui_field_facts(StateUIObjectRef handle, int32_t *facts) {
    try {
        auto field = boxOf(handle);
        if (!field) {
            // A password box holds none of these.
            int32_t const none[] = {0, 0, 0, -1, 0, 0, 0, 0, 0};
            std::memcpy(facts, none, sizeof none);
            return;
        }
        auto names = field.InputScope() ? field.InputScope().Names() : nullptr;
        int32_t const read[] = {
            field.IsReadOnly(), field.IsSpellCheckEnabled(), field.IsTextPredictionEnabled(),
            names && names.Size() > 0 ? static_cast<int32_t>(names.GetAt(0).NameValue()) : -1,
            static_cast<int32_t>(field.TextAlignment()), field.SelectionStart(), field.SelectionLength(),
            field.PlaceholderForeground() != nullptr, field.AcceptsReturn(),
        };
        std::memcpy(facts, read, sizeof read);
    } catch (...) {
        report("reading a field");
    }
}

extern "C" void stateui_winui_search_type(StateUIObjectRef handle, char const *utf8) {
    try {
        // The box's own text box, which its template holds: words changed there are the user's to the search box.
        std::vector<xaml::DependencyObject> left{as<xaml::DependencyObject>(handle)};
        while (!left.empty()) {
            auto at = left.back();
            left.pop_back();
            if (auto box = at.try_as<controls::TextBox>()) {
                box.Text(text(utf8));
                return;
            }
            for (int32_t index = 0, count = media::VisualTreeHelper::GetChildrenCount(at); index < count; ++index)
                left.push_back(media::VisualTreeHelper::GetChild(at, index));
        }
    } catch (...) {
        report("typing in a search box");
    }
}

extern "C" void stateui_winui_search_submit_as_user(StateUIObjectRef handle) {
    try {
        // A search box's automation peer submits its query as its own button does.
        pattern<provider::IInvokeProvider>(as<xaml::UIElement>(handle), PatternInterface::Invoke).Invoke();
    } catch (...) {
        report("submitting a search as the user");
    }
}
