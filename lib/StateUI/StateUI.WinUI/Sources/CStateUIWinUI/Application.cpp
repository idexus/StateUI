// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// WinUI started on the calling thread - its own loop, or embedded in a thread
// with none - the doorbell's post onto the UI thread's queue, and the frames.
// Design: docs/design/platforms/winui/runtime.md#starting

#include "Relay.h"

#include <chrono>
#include <io.h>

#include <winrt/Windows.UI.Xaml.Interop.h>
#include <winrt/Microsoft.UI.Dispatching.h>
#include <winrt/Microsoft.UI.Xaml.Hosting.h>
#include <winrt/Microsoft.UI.Xaml.Markup.h>
#include <winrt/Microsoft.UI.Xaml.Media.h>
#include <winrt/Microsoft.UI.Xaml.XamlTypeInfo.h>
#include <winrt/Microsoft.Windows.AppLifecycle.h>
#include <winrt/Windows.ApplicationModel.Activation.h>

#include <sstream>
#include <thread>

namespace stateui {
    StateUIWinUICallbacks callbacks{};

    namespace {
        winrt::Microsoft::UI::Dispatching::DispatcherQueue queue{nullptr};
        winrt::event_token rendering{};
        bool holding = false;

        /// The link the application was started with, given once WinUI stands; empty for none.
        std::string startLink;

        /// The application: WinUI's control resources and their type information, with no XAML file.
        /// Design: docs/design/platforms/winui/runtime.md#an-application-with-no-xaml
        struct StateUIApplication : xaml::ApplicationT<StateUIApplication, xaml::Markup::IXamlMetadataProvider> {
            explicit StateUIApplication(bool embedded) : embedded(embedded) {
                // A layout WinUI gives up on ends the process unless it is handled: it is told, and the application
                // goes on. Design: docs/design/platforms/winui/layout.md#a-layout-that-does-not-settle
                UnhandledException(guarded("handling UnhandledException",
                    [](IInspectable const &, xaml::UnhandledExceptionEventArgs const &args) {
                    if (args.Exception().value != layoutCycle) {
                        std::fprintf(stderr, "StateUI WinUI: an exception nobody took ends the application: 0x%08x %s\n",
                                     static_cast<unsigned>(args.Exception().value), winrt::to_string(args.Message()).c_str());
                        std::fflush(stderr);
                        return;
                    }
                    args.Handled(true);
                    if (callbacks.layoutDidNotSettle) callbacks.layoutDidNotSettle();
                }));
            }

            /// WinUI's word for a layout that did not settle in its passes: `E_LAYOUTCYCLE`.
            static constexpr int32_t layoutCycle = static_cast<int32_t>(0x802B0014);

            void OnLaunched(xaml::LaunchActivatedEventArgs const &) {
                try {
                    if (embedded) return;
                    Resources().MergedDictionaries().Append(controls::XamlControlsResources());
                    queue = winrt::Microsoft::UI::Dispatching::DispatcherQueue::GetForCurrentThread();
                    callbacks.launched();
                    if (!startLink.empty() && callbacks.linkOpened) callbacks.linkOpened(startLink.c_str());
                } catch (...) {
                    report("launching");
                }
            }

            xaml::Markup::IXamlType GetXamlType(winrt::Windows::UI::Xaml::Interop::TypeName const &type) {
                return provider().GetXamlType(type);
            }

            xaml::Markup::IXamlType GetXamlType(winrt::hstring const &name) {
                return provider().GetXamlType(name);
            }

            winrt::com_array<xaml::Markup::XmlnsDefinition> GetXmlnsDefinitions() {
                return provider().GetXmlnsDefinitions();
            }

            /// Made on the first question, as the XAML compiler's own provider is.
            xaml::XamlTypeInfo::XamlControlsXamlMetaDataProvider provider() {
                if (!types) types = xaml::XamlTypeInfo::XamlControlsXamlMetaDataProvider();
                return types;
            }

            bool embedded;
            xaml::XamlTypeInfo::XamlControlsXamlMetaDataProvider types{nullptr};
        };

        /// Loads the Windows App SDK's runtime the application carries, which registers its classes.
        void loadRuntime() {
            auto runtime = LoadLibraryExW(L"Microsoft.WindowsAppRuntime.dll", nullptr, 0);
            if (!runtime) winrt::throw_last_error();
            using EnsureIsLoaded = HRESULT(__stdcall *)();
            auto ensure = reinterpret_cast<EnsureIsLoaded>(GetProcAddress(runtime, "WindowsAppRuntime_EnsureIsLoaded"));
            if (ensure) winrt::check_hresult(ensure());
        }

        namespace lifecycle = winrt::Microsoft::Windows::AppLifecycle;

        /// The link an activation carries - a protocol's address; empty for any other.
        std::string linkOf(lifecycle::AppActivationArguments const &activation) {
            if (activation.Kind() != lifecycle::ExtendedActivationKind::Protocol) return {};
            auto protocol = activation.Data().as<winrt::Windows::ApplicationModel::Activation::IProtocolActivatedEventArgs>();
            return winrt::to_string(protocol.Uri().AbsoluteUri());
        }

        /// The lines of `text`, each as Windows' words, empty ones left out.
        std::vector<winrt::hstring> linesOf(std::string const &text) {
            std::vector<winrt::hstring> named;
            std::istringstream lines(text);
            for (std::string line; std::getline(lines, line);) {
                if (!line.empty()) named.push_back(winrt::to_hstring(line));
            }
            return named;
        }

        /// Takes away what the programs `stale` names - one a line - registered of `schemes`, and registers each
        /// scheme for the program at `path`, shown under `name`, its picture the program's.
        /// Design: docs/design/platforms/winui/runtime.md#a-link-opened
        void registerLinks(std::vector<winrt::hstring> const &schemes, std::string const &name, std::string const &stale,
            winrt::hstring const &path) {
            for (auto const &scheme : schemes) {
                // A copy's registration taken away by other means is no failure of this start.
                for (auto const &gone : linesOf(stale)) {
                    try {
                        lifecycle::ActivationRegistrationManager::UnregisterForProtocolActivation(scheme, gone);
                    } catch (...) {}
                }
                lifecycle::ActivationRegistrationManager::RegisterForProtocolActivation(
                    scheme, path, name.empty() ? scheme : winrt::to_hstring(name), path);
            }
        }

        /// Registers `schemes` - one a line - as the application's links under its `name`, after taking away the
        /// registrations of the copies `stale` names, and makes the process its one instance: a second start hands its
        /// activation to the first, waiting on a thread of its own as the STA may not wait. Whether this process goes
        /// on; a start with no schemes always does.
        /// Design: docs/design/platforms/winui/runtime.md#a-link-opened
        bool soleInstance(std::string const &schemes, std::string const &name, std::string const &stale) {
            auto named = linesOf(schemes);
            if (named.empty()) return true;

            wchar_t path[MAX_PATH]{};
            GetModuleFileNameW(nullptr, path, MAX_PATH);
            registerLinks(named, name, stale, path);
            auto activation = lifecycle::AppInstance::GetCurrent().GetActivatedEventArgs();
            auto first = lifecycle::AppInstance::FindOrRegisterForKey(L"stateui.main");
            if (!first.IsCurrent()) {
                std::thread([&] { first.RedirectActivationToAsync(activation).get(); }).join();
                return false;
            }
            startLink = linkOf(activation);
            first.Activated(guarded("handling Activated", [](auto &&, lifecycle::AppActivationArguments const &later) {
                auto link = linkOf(later);
                if (link.empty()) return;
                runOnUIThread([link] { if (callbacks.linkOpened) callbacks.linkOpened(link.c_str()); });
            }));
            return true;
        }

        /// Whether the process was given no handle for the stream: a windowed application started with its output
        /// left where it was.
        bool unhanded(DWORD stream) {
            auto handle = GetStdHandle(stream);
            return handle == nullptr || handle == INVALID_HANDLE_VALUE;
        }

        /// A windowed application started from a console writes to that console - a terminal, the editor's task -
        /// where its output was not sent elsewhere; started by itself it has none, and opens none.
        /// Design: docs/design/platforms/winui/runtime.md#a-windowed-application
        void writeToTheStartingConsole() {
            bool out = unhanded(STD_OUTPUT_HANDLE), err = unhanded(STD_ERROR_HANDLE);
            if (!(out || err) || !AttachConsole(ATTACH_PARENT_PROCESS)) return;

            FILE *reopened = nullptr;
            if (out && freopen_s(&reopened, "CONOUT$", "w", stdout) == 0) _dup2(_fileno(stdout), 1);
            if (err && freopen_s(&reopened, "CONOUT$", "w", stderr) == 0) _dup2(_fileno(stderr), 2);
        }
    }
}

namespace stateui {
    void post(void (*work)()) {
        try {
            if (queue) queue.TryEnqueue(guarded("handling TryEnqueue", [work] { work(); }));
        } catch (...) {
            report("posting work to the UI thread");
        }
    }

    void runOnUIThread(std::function<void()> work) {
        try {
            if (queue) queue.TryEnqueue(guarded("handling TryEnqueue", [work = std::move(work)] { work(); }));
        } catch (...) {
            report("handing work to the UI thread");
        }
    }
}

using namespace stateui;

extern "C" int32_t stateui_winui_run(
    StateUIWinUICallbacks const *given, char const *schemes, char const *name, char const *stale) {
    callbacks = *given;
    writeToTheStartingConsole();
    try {
        loadRuntime();
        winrt::init_apartment(winrt::apartment_type::single_threaded);
        if (!soleInstance(schemes ? schemes : "", name ? name : "", stale ? stale : "")) return 0;
        xaml::Application::Start(guarded("starting the application", [](auto &&) { winrt::make<StateUIApplication>(false); }));
        return 0;
    } catch (...) {
        return report("starting WinUI");
    }
}

extern "C" bool stateui_winui_register_links(char const *schemes, char const *name, char const *stale, char const *path) {
    try {
        registerLinks(linesOf(schemes), name, stale, winrt::to_hstring(path));
        return true;
    } catch (...) {
        report("registering links");
        return false;
    }
}

extern "C" void stateui_winui_unregister_link(char const *scheme, char const *path) {
    try {
        lifecycle::ActivationRegistrationManager::UnregisterForProtocolActivation(
            winrt::to_hstring(scheme), winrt::to_hstring(path));
    } catch (...) {
        report("taking a link away");
    }
}

extern "C" int32_t stateui_winui_embed(StateUIWinUICallbacks const *given) {
    callbacks = *given;
    try {
        static bool embedded = false;
        if (embedded) return 0;
        loadRuntime();
        winrt::init_apartment(winrt::apartment_type::single_threaded);
        // The thread's WinUI itself: destroyed as the process exits, in the reverse of the order it stood up in,
        // which is WinUI's own shutdown - kept past it, the process ends in an access violation.
        static auto controller = winrt::Microsoft::UI::Dispatching::DispatcherQueueController::CreateOnCurrentThread();
        // The application first: InitializeForCurrentThread takes its type information, and calls its OnLaunched.
        static auto application = winrt::make<StateUIApplication>(true);
        static auto manager = xaml::Hosting::WindowsXamlManager::InitializeForCurrentThread();
        application.Resources().MergedDictionaries().Append(controls::XamlControlsResources());
        queue = controller.DispatcherQueue();
        embedded = true;
        return 0;
    } catch (...) {
        return report("embedding WinUI");
    }
}

extern "C" void stateui_winui_pump(double seconds) {
    try {
        auto until = std::chrono::steady_clock::now() + std::chrono::duration<double>(seconds);
        MSG message;
        do {
            while (PeekMessageW(&message, nullptr, 0, 0, PM_REMOVE)) {
                TranslateMessage(&message);
                DispatchMessageW(&message);
            }
            MsgWaitForMultipleObjects(0, nullptr, FALSE, 5, QS_ALLINPUT);
        } while (std::chrono::steady_clock::now() < until);
    } catch (...) {
        report("running the thread's messages");
    }
}

extern "C" void stateui_winui_post_turn(void) {
    try {
        if (queue) queue.TryEnqueue(guarded("handling TryEnqueue", [] { callbacks.turn(); }));
    } catch (...) {
        report("posting a turn");
    }
}

extern "C" void stateui_winui_hold_frames(bool hold) {
    if (hold == holding) return;
    try {
        if (hold) {
            rendering = xaml::Media::CompositionTarget::Rendering(
                guarded("handling Rendering", [](IInspectable const &, IInspectable const &) { callbacks.frame(); }));
        } else {
            xaml::Media::CompositionTarget::Rendering(rendering);
        }
        // Held only once WinUI took it: a subscription that failed is asked for again at the next hold.
        holding = hold;
    } catch (...) {
        report("holding the frames");
    }
}

extern "C" bool stateui_winui_holds_frames(void) {
    try {
        return holding;
    } catch (...) {
        report("reading whether frames are held");
        return false;
    }
}

extern "C" StateUIObjectRef stateui_winui_retain(StateUIObjectRef object) {
    try {
        if (object) reinterpret_cast<::IUnknown *>(object)->AddRef();
        return object;
    } catch (...) {
        report("holding an object");
        return nullptr;
    }
}

extern "C" void stateui_winui_release(StateUIObjectRef object) {
    try {
        if (object) reinterpret_cast<::IUnknown *>(object)->Release();
    } catch (...) {
        report("letting go of an object");
    }
}
