// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// An entry whose choice destroys something - a menu's item, a bar's action - draws its words in the theme's
// critical color, named in its own resources for the light theme and the dark.
// Design: docs/design/platforms/winui/pages.md#a-destructive-entry

#include "Relay.h"

using namespace stateui;

namespace {
    /// The name the mark's own dictionary holds beside the names it colors: another naming of the same keys - a
    /// link's words' color while it holds content - is no mark.
    wchar_t const *const mark = L"StateUIDestructiveMark";

    /// Whether `dictionary` is a mark's, naming `name`.
    bool marks(xaml::ResourceDictionary const &dictionary, wchar_t const *name) {
        for (auto const &theme : dictionary.ThemeDictionaries()) {
            auto themed = theme.Value().try_as<xaml::ResourceDictionary>();
            if (themed && ownBrush(themed, mark) && ownBrush(themed, name)) return true;
        }
        return false;
    }
}

void stateui::markDestructive(xaml::FrameworkElement const &entry, std::vector<std::wstring> const &names) {
    std::vector<std::pair<std::wstring, std::wstring>> brushes{{mark, L"{ThemeResource SystemFillColorCritical}"}};
    for (auto const &name : names) brushes.emplace_back(name, L"{ThemeResource SystemFillColorCritical}");
    nameThemedBrushes(entry, brushes);
}

bool stateui::isDestructive(xaml::FrameworkElement const &entry, wchar_t const *name) {
    for (auto const &dictionary : entry.Resources().MergedDictionaries())
        if (marks(dictionary, name)) return true;
    return false;
}

void stateui::unmarkDestructive(xaml::FrameworkElement const &entry, wchar_t const *name) {
    auto merged = entry.Resources().MergedDictionaries();
    for (uint32_t index = merged.Size(); index-- > 0;)
        if (marks(merged.GetAt(index), name)) merged.RemoveAt(index);
}
