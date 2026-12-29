// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What the application asks of the platform: the time of day, a zone's
// distance from UTC, a word to a screen reader, the keyboard's focus, and the
// stores the application's kept values and scenes stand in.
// Design: docs/design/platforms/winui/runtime.md#acts

#include "Relay.h"

#include <icu.h>
#include <shlobj.h>

#include <algorithm>
#include <cstring>
#include <string>

#include <winrt/Windows.Globalization.h>
#include <winrt/Microsoft.UI.Xaml.Automation.Peers.h>
#include <winrt/Microsoft.UI.Xaml.Input.h>

using namespace stateui;
namespace peers = winrt::Microsoft::UI::Xaml::Automation::Peers;
namespace input = winrt::Microsoft::UI::Xaml::Input;

namespace {
    /// The folder the stores stand in; empty for the application's own under the user's local data.
    std::wstring storeFolder;

    std::wstring storePath(char const *file) {
        auto folder = storeFolder;
        if (folder.empty()) {
            PWSTR local = nullptr;
            if (SHGetKnownFolderPath(FOLDERID_LocalAppData, 0, nullptr, &local) == S_OK) folder = local;
            CoTaskMemFree(local);
            wchar_t executable[MAX_PATH] = {};
            GetModuleFileNameW(nullptr, executable, MAX_PATH);
            std::wstring name(executable);
            name = name.substr(name.find_last_of(L"\\/") + 1);
            folder += L"\\" + name.substr(0, name.find_last_of(L'.'));
        }
        CreateDirectoryW(folder.c_str(), nullptr);
        return folder + L"\\" + winrt::to_hstring(std::string_view(file ? file : "")).c_str();
    }

    /// Copies `text` into the caller's buffer as far as it reaches; answers the whole length.
    int32_t hand(std::string const &text, char *utf8, int32_t capacity) {
        if (utf8 && capacity > 0) {
            auto count = std::min<size_t>(text.size(), static_cast<size_t>(capacity - 1));
            std::memcpy(utf8, text.data(), count);
            utf8[count] = 0;
        }
        return static_cast<int32_t>(text.size());
    }

    /// The element holding the keyboard's focus in `element`'s window; null for none.
    xaml::DependencyObject focused(xaml::UIElement const &element) {
        auto root = element.XamlRoot();
        return root ? input::FocusManager::GetFocusedElement(root).try_as<xaml::DependencyObject>() : nullptr;
    }

    /// Whether `inner` is `outer` or stands inside it.
    bool within(xaml::DependencyObject inner, xaml::DependencyObject const &outer) {
        for (; inner; inner = xaml::Media::VisualTreeHelper::GetParent(inner))
            if (inner == outer) return true;
        return false;
    }

    /// Takes the focus off whatever holds it in `element`'s window: its content takes it for a moment, as no
    /// control; whether anything held it.
    bool letGoOfFocus(xaml::UIElement const &element) {
        auto root = element.XamlRoot();
        auto content = root ? root.Content() : nullptr;
        if (!content || !focused(element)) return false;
        auto stop = content.IsTabStop();
        content.IsTabStop(true);
        content.Focus(xaml::FocusState::Programmatic);
        content.IsTabStop(stop);
        return true;
    }
}

extern "C" void stateui_winui_clock(int32_t *time) {
    try {
        SYSTEMTIME now;
        GetLocalTime(&now);
        time[0] = now.wYear;
        time[1] = now.wMonth;
        time[2] = now.wDay;
        time[3] = now.wHour;
        time[4] = now.wMinute;
        time[5] = now.wSecond;
        time[6] = now.wMilliseconds;
    } catch (...) {
        report("reading the clock");
    }
}

extern "C" bool stateui_winui_utc_offset(char const *zone, int32_t year, int32_t month, int32_t day, int32_t *minutes) {
    try {
        auto name = zone ? winrt::to_hstring(std::string_view(zone)) : winrt::hstring();
        UErrorCode status = U_ZERO_ERROR;
        if (zone) {
            UBool system = false;
            UChar canonical[128];
            ucal_getCanonicalTimeZoneID(reinterpret_cast<UChar const *>(name.c_str()), static_cast<int32_t>(name.size()),
                                        canonical, 128, &system, &status);
            if (U_FAILURE(status) || !system) return false;
        }
        auto calendar = ucal_open(zone ? reinterpret_cast<UChar const *>(name.c_str()) : nullptr,
                                  zone ? static_cast<int32_t>(name.size()) : 0, nullptr, UCAL_GREGORIAN, &status);
        if (U_FAILURE(status)) return false;
        // The day's noon: a day's offset is its own, whatever hour its summer time begins or ends at.
        if (year > 0) ucal_setDateTime(calendar, year, month - 1, day, 12, 0, 0, &status);
        auto offset = ucal_get(calendar, UCAL_ZONE_OFFSET, &status) + ucal_get(calendar, UCAL_DST_OFFSET, &status);
        ucal_close(calendar);
        if (U_FAILURE(status)) return false;
        *minutes = offset / 60000;
        return true;
    } catch (...) {
        report("reading a zone's distance from UTC");
        return false;
    }
}

extern "C" bool stateui_winui_utc_offset_at(int64_t second, int32_t *seconds) {
    try {
        UErrorCode status = U_ZERO_ERROR;
        auto calendar = ucal_open(nullptr, 0, nullptr, UCAL_GREGORIAN, &status);
        if (U_FAILURE(status)) return false;
        ucal_setMillis(calendar, static_cast<UDate>(second) * 1000, &status);
        auto offset = ucal_get(calendar, UCAL_ZONE_OFFSET, &status) + ucal_get(calendar, UCAL_DST_OFFSET, &status);
        ucal_close(calendar);
        if (U_FAILURE(status)) return false;
        *seconds = offset / 1000;
        return true;
    } catch (...) {
        report("reading the device's distance from UTC");
        return false;
    }
}

extern "C" void stateui_winui_announce(StateUIObjectRef handle, char const *utf8) {
    try {
        auto element = as<xaml::UIElement>(handle);
        auto peer = peers::FrameworkElementAutomationPeer::FromElement(element);
        if (!peer) peer = peers::FrameworkElementAutomationPeer::CreatePeerForElement(element);
        if (peer) {
            peer.RaiseNotificationEvent(peers::AutomationNotificationKind::Other,
                                        peers::AutomationNotificationProcessing::ImportantMostRecent,
                                        text(utf8), L"StateUI");
        }
    } catch (...) {
        report("announcing");
    }
}

extern "C" bool stateui_winui_focus(StateUIObjectRef handle, bool focus) {
    try {
        auto element = as<xaml::UIElement>(handle);
        if (!focus) return within(focused(element), element) && letGoOfFocus(element);
        auto target = element.IsTabStop() || element.try_as<controls::Control>()
            ? element.as<xaml::DependencyObject>() : input::FocusManager::FindFirstFocusableElement(element);
        auto takes = target ? target.try_as<xaml::UIElement>() : nullptr;
        return takes && takes.Focus(xaml::FocusState::Programmatic);
    } catch (...) {
        report("moving the keyboard's focus");
        return false;
    }
}

void stateui::pressBesideBarSearch(xaml::UIElement const &root, xaml::DependencyObject const &target) {
    for (auto item = focused(root); item; item = xaml::Media::VisualTreeHelper::GetParent(item)) {
        auto search = item.try_as<controls::AutoSuggestBox>();
        if (!search) continue;
        if (winrt::unbox_value_or<winrt::hstring>(search.Tag(), L"") == L"barSearch" && !within(target, search))
            letGoOfFocus(search);
        return;
    }
}

bool stateui::holdsFocus(xaml::UIElement const &element) {
    return within(focused(element), element);
}

extern "C" StateUIObjectRef stateui_winui_focused_descendant(StateUIObjectRef handle) {
    try {
        auto element = as<xaml::UIElement>(handle);
        auto current = focused(element);
        return current && within(current, element) ? detach(current.try_as<xaml::UIElement>()) : nullptr;
    } catch (...) {
        report("reading the focused descendant");
        return nullptr;
    }
}

extern "C" bool stateui_winui_focused(StateUIObjectRef handle) {
    try {
        return holdsFocus(as<xaml::UIElement>(handle));
    } catch (...) {
        report("reading the keyboard's focus");
        return false;
    }
}

extern "C" int32_t stateui_winui_tab(StateUIObjectRef handle, char *utf8, int32_t capacity) {
    try {
        auto element = as<xaml::UIElement>(handle);
        input::FindNextElementOptions options;
        options.SearchRoot(element.XamlRoot().Content());
        input::FocusManager::TryMoveFocus(input::FocusNavigationDirection::Next, options);
        auto now = focused(element);
        return hand(now ? winrt::to_string(winrt::get_class_name(now)) : std::string(), utf8, capacity);
    } catch (...) {
        report("moving the focus as Tab does");
        return hand({}, utf8, capacity);
    }
}

extern "C" bool stateui_winui_hide_keyboard(StateUIObjectRef handle) {
    try {
        auto held = focused(as<xaml::UIElement>(handle));
        bool typing = held && (held.try_as<controls::TextBox>() || held.try_as<controls::PasswordBox>());
        return typing && letGoOfFocus(as<xaml::UIElement>(handle));
    } catch (...) {
        report("taking the keyboard down");
        return false;
    }
}

extern "C" void stateui_winui_set_store(char const *utf8) {
    try {
        storeFolder = winrt::to_hstring(std::string_view(utf8 ? utf8 : "")).c_str();
    } catch (...) {
        report("naming the stores' folder");
    }
}

extern "C" int32_t stateui_winui_stored(char const *name, char *utf8, int32_t capacity) {
    try {
        std::string text;
        FILE *file = nullptr;
        if (_wfopen_s(&file, storePath(name).c_str(), L"rb") == 0 && file) {
            char buffer[4096];
            for (size_t read; (read = std::fread(buffer, 1, sizeof buffer, file)) > 0;) text.append(buffer, read);
            std::fclose(file);
        }
        return hand(text, utf8, capacity);
    } catch (...) {
        report("reading a store");
        return 0;
    }
}

extern "C" bool stateui_winui_store(char const *name, char const *utf8) {
    try {
        auto path = storePath(name);
        auto writing = path + L".writing";
        FILE *file = nullptr;
        if (_wfopen_s(&file, writing.c_str(), L"wb") != 0 || !file) return false;
        auto length = std::strlen(utf8 ? utf8 : "");
        bool written = std::fwrite(utf8 ? utf8 : "", 1, length, file) == length;
        written = std::fclose(file) == 0 && written;
        // The whole store is written aside and then takes the old one's place, so a failed write keeps the old.
        return written && MoveFileExW(writing.c_str(), path.c_str(), MOVEFILE_REPLACE_EXISTING);
    } catch (...) {
        report("writing a store");
        return false;
    }
}
