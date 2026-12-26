// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A view's drags - its words carried away, words or files dropped on it - as WinUI's own drag and drop. Each handler
// names its view by number and holds nothing of the element it hangs on; it asks what the view offers as it runs.
// Design: docs/design/platforms/winui/input.md#a-drag-between-views

#include "Relay.h"
#include "LocalDragPointer.h"

#include <limits>
#include <memory>
#include <thread>
#include <unordered_map>

#include <winrt/Microsoft.UI.Dispatching.h>
#include <winrt/Windows.ApplicationModel.DataTransfer.h>
#include <winrt/Windows.Storage.h>

using namespace stateui;
using winrt::Windows::Foundation::AsyncStatus;
using winrt::Windows::Foundation::IAsyncOperation;
using winrt::Windows::Foundation::Collections::IVectorView;
namespace transfer = winrt::Windows::ApplicationModel::DataTransfer;
namespace storage = winrt::Windows::Storage;

namespace {
    /// How many views' handlers hang on their elements now.
    int32_t hangs = 0;

    /// What a part's drag carries: its kind alone, which no other view takes.
    constexpr wchar_t partFormat[] = L"org.stateui.local-value";

    /// The part whose drag is under way: its view, 0 for none, and its element.
    int64_t partView = 0;
    /// Where the part was let go on its surface, in the window's content; no number before.
    double droppedX = std::numeric_limits<double>::quiet_NaN(), droppedY = std::numeric_limits<double>::quiet_NaN();
    winrt::weak_ref<xaml::UIElement> partElement;

    /// The surface owning each part, as Swift tells it from the host layer (`localDropTarget`): no surface around the
    /// owner, nor one of another scope, takes the part.
    std::unordered_map<void *, winrt::weak_ref<xaml::UIElement>> partOwners;

    /// Whether `surface` owns `part`.
    bool owns(xaml::UIElement const &surface, xaml::UIElement const &part) {
        auto found = partOwners.find(winrt::get_abi(part));
        auto owner = found == partOwners.end() ? nullptr : found->second.get();
        return owner && owner == surface;
    }

    /// Whether `part` stands within `surface`.
    bool within(xaml::UIElement const &part, xaml::UIElement const &surface) {
        for (xaml::DependencyObject node = part; node; node = xaml::Media::VisualTreeHelper::GetParent(node)) {
            if (node == surface) return true;
        }
        return false;
    }

    /// The handlers a local drop surface hangs to take its own parts.
    struct PartTarget {
        xaml::UIElement::DragEnter_revoker entered;
        xaml::UIElement::DragOver_revoker over;
        xaml::UIElement::Drop_revoker dropped;
        /// Whether the surface's proposal refuses its part where it is dragged now: WinUI shows no drop there.
        bool refused = false;
    };
    std::unordered_map<void *, std::unique_ptr<PartTarget>> partTargets;

    /// What `surface` answers a part of its own dragged over it: none where its proposal refuses the part, else a move.
    transfer::DataPackageOperation partOperation(xaml::UIElement const &surface) {
        auto target = partTargets.find(winrt::get_abi(surface));
        bool refused = target != partTargets.end() && target->second->refused;
        return refused ? transfer::DataPackageOperation::None : transfer::DataPackageOperation::Move;
    }

    /// The handlers a view hangs on its element, taken off as they go: its offer gone, or moved to another element.
    struct Hung {
        winrt::weak_ref<xaml::UIElement> on;
        std::unique_ptr<LocalDragPointer> localPointer;
        xaml::UIElement::DragStarting_revoker starting;
        xaml::UIElement::DropCompleted_revoker completed;
        xaml::UIElement::DragEnter_revoker entered;
        xaml::UIElement::DragOver_revoker over;
        xaml::UIElement::DragLeave_revoker left;
        xaml::UIElement::Drop_revoker dropped;

        Hung() { ++hangs; }
        ~Hung() { --hangs; }
        Hung(Hung const &) = delete;
        Hung &operator=(Hung const &) = delete;
    };

    /// What a view offers and takes of a drag, and its handlers on the element they hang on - another stands in a
    /// password field's place.
    struct Offered {
        winrt::hstring words;
        bool draggable = false;
        bool part = false;
        bool takesWords = false;
        bool takesFiles = false;
        std::unique_ptr<Hung> hung;
    };

    std::unordered_map<int64_t, Offered> offered;

    Offered *offer(int64_t view) {
        auto found = offered.find(view);
        return found != offered.end() ? &found->second : nullptr;
    }

    /// Tells the host what the view heard of a drag, a drop with its words.
    void tell(int64_t view, StateUIDragHeard heard, std::string const &words = {}) {
        callbacks.dragHeard(view, heard, words.c_str());
    }

    /// Whether the drag carries what the view takes.
    bool taken(Offered const &entry, transfer::DataPackageView const &data) {
        return (entry.takesWords && data.Contains(transfer::StandardDataFormats::Text()))
            || (entry.takesFiles && data.Contains(transfer::StandardDataFormats::StorageItems()));
    }

    /// The files a drop held, told by their paths and names.
    void tellFiles(int64_t view, std::vector<std::string> const &paths, std::vector<std::string> const &names) {
        std::vector<char const *> pathPointers, namePointers;
        for (auto const &path : paths) pathPointers.push_back(path.c_str());
        for (auto const &name : names) namePointers.push_back(name.c_str());
        callbacks.filesDragged(view, static_cast<int32_t>(paths.size()), pathPointers.data(), namePointers.data());
    }

    /// What a drop holds, its files or its words, read and told, and then its deferral completed by `end`: both on the
    /// UI thread, the one XAML takes a deferral's end on. What comes from another application is read on another.
    /// Design: docs/design/platforms/winui/input.md#a-drag-between-views
    void readDrop(transfer::DataPackageView const &data, int64_t view, bool files, std::function<void()> const &end) {
        if (files) {
            data.GetStorageItemsAsync().Completed(guarded("handling a drop's files", [view, end](
                IAsyncOperation<IVectorView<storage::IStorageItem>> const &found, AsyncStatus status) {
                std::vector<std::string> paths, names;
                if (status == AsyncStatus::Completed) {
                    for (auto const &item : found.GetResults()) {
                        paths.push_back(winrt::to_string(item.Path()));
                        names.push_back(winrt::to_string(item.Name()));
                    }
                }
                runOnUIThread([view, end, paths, names] {
                    tellFiles(view, paths, names);
                    end();
                });
            }));
            return;
        }
        data.GetTextAsync().Completed(guarded("handling a drop's words", [view, end](
            IAsyncOperation<winrt::hstring> const &text, AsyncStatus status) {
            auto words = status == AsyncStatus::Completed ? winrt::to_string(text.GetResults()) : std::string{};
            runOnUIThread([view, end, words] {
                tell(view, StateUIDragHeardDropped, words);
                end();
            });
        }));
    }

    /// Hangs every handler on `element`, once.
    std::unique_ptr<Hung> hang(xaml::UIElement const &element, int64_t view) {
        auto hung = std::make_unique<Hung>();
        hung->on = winrt::make_weak(element);
        hung->starting = element.DragStarting(winrt::auto_revoke, guarded("handling DragStarting",
            [view](xaml::UIElement const &sender, xaml::DragStartingEventArgs const &args) {
            auto *entry = offer(view);
            if (entry && entry->part) {
                if (entry->hung->localPointer) entry->hung->localPointer->clear();
                if (partView && partView != view) {
                    if (auto source = partElement.get(); source && within(source, sender)) return;
                }
                args.Data().SetData(partFormat, winrt::box_value(L""));
                args.Data().RequestedOperation(transfer::DataPackageOperation::Move);
                partView = view;
                partElement = winrt::make_weak(sender);
                droppedX = droppedY = std::numeric_limits<double>::quiet_NaN();
                auto inWindow = args.GetPosition(nullptr);
                callbacks.partDragged(view, StateUIGesturePhaseBegan, inWindow.X, inWindow.Y);
                return;
            }
            if (!entry || !entry->draggable) return;
            args.Data().SetText(entry->words);
            args.Data().RequestedOperation(transfer::DataPackageOperation::Copy);
            tell(view, StateUIDragHeardStarted);
        }));
        hung->completed = element.DropCompleted(winrt::auto_revoke, guarded("handling DropCompleted",
            [view](xaml::UIElement const &, xaml::DropCompletedEventArgs const &args) {
            auto *entry = offer(view);
            if (entry && entry->part) {
                if (partView != view) return;
                partView = 0;
                // Taken by its surface, the drag ends; let go anywhere else, or taken away, it is cancelled.
                auto taken = args.DropResult() == transfer::DataPackageOperation::Move;
                callbacks.partDragged(view, taken ? StateUIGesturePhaseEnded : StateUIGesturePhaseCancelled, droppedX, droppedY);
                return;
            }
            if (entry && entry->draggable) tell(view, StateUIDragHeardEnded);
        }));
        auto over = [view](IInspectable const &, xaml::DragEventArgs const &args) {
            auto *entry = offer(view);
            if (!entry || !taken(*entry, args.DataView())) return;
            args.AcceptedOperation(transfer::DataPackageOperation::Copy);
            args.Handled(true);
            tell(view, StateUIDragHeardOver);
        };
        hung->entered = element.DragEnter(winrt::auto_revoke, guarded("handling DragEnter", over));
        hung->over = element.DragOver(winrt::auto_revoke, guarded("handling DragOver", over));
        hung->left = element.DragLeave(winrt::auto_revoke, guarded("handling DragLeave", [view](IInspectable const &, xaml::DragEventArgs const &args) {
            auto *entry = offer(view);
            if (entry && taken(*entry, args.DataView())) tell(view, StateUIDragHeardLeft);
        }));
        hung->dropped = element.Drop(winrt::auto_revoke, guarded("handling Drop", [view](IInspectable const &, xaml::DragEventArgs const &args) {
            auto *entry = offer(view);
            auto data = args.DataView();
            if (!entry || !taken(*entry, data)) return;
            args.Handled(true);
            auto files = entry->takesFiles && data.Contains(transfer::StandardDataFormats::StorageItems());
            readDrop(data, view, files, [deferral = args.GetDeferral()] { deferral.Complete(); });
        }));
        return hung;
    }
}

extern "C" void stateui_winui_offer_drag(
    StateUIObjectRef handle, int64_t view, char const *words, bool takesWords, bool takesFiles, bool part) {
    try {
        auto element = as<xaml::UIElement>(handle);
        if (!part && partView == view) {
            partView = 0;
            partElement = {};
        }
        element.CanDrag(words != nullptr || part);
        element.AllowDrop(takesWords || takesFiles || partTargets.contains(winrt::get_abi(element)));
        // A view offering nothing - one that left among them - is forgotten, its handlers taken off its element.
        if (!words && !takesWords && !takesFiles && !part) {
            offered.erase(view);
            return;
        }
        auto &entry = offered[view];
        entry.draggable = words != nullptr;
        entry.part = part;
        entry.words = words ? winrt::to_hstring(words) : winrt::hstring{};
        entry.takesWords = takesWords;
        entry.takesFiles = takesFiles;
        if (!entry.hung || entry.hung->on.get() != element) entry.hung = hang(element, view);
        if (part && !entry.hung->localPointer) entry.hung->localPointer = std::make_unique<LocalDragPointer>(element);
        if (!part) entry.hung->localPointer.reset();
    } catch (...) {
        report("offering a drag");
    }
}

extern "C" void stateui_winui_take_parts(StateUIObjectRef handle, bool taking, bool otherDrops) {
    try {
        auto surface = as<xaml::UIElement>(handle);
        surface.AllowDrop(taking || otherDrops);
        auto key = winrt::get_abi(surface);
        if (!taking) {
            partTargets.erase(key);
            return;
        }
        if (partTargets.contains(key)) return;
        auto target = std::make_unique<PartTarget>();
        // Let go, the part only stands there: a move told now would propose anew what was never shown.
        auto stands = [](IInspectable const &sender, xaml::DragEventArgs const &args, bool dropped) {
            auto part = partElement.get();
            auto surface = sender.as<xaml::UIElement>();
            if (!partView || !part || !args.DataView().Contains(partFormat) || !owns(surface, part)) return;
            args.AcceptedOperation(partOperation(surface));
            args.Handled(true);
            auto at = args.GetPosition(nullptr);
            if (dropped) {
                droppedX = at.X;
                droppedY = at.Y;
            } else {
                callbacks.partDragged(partView, StateUIGesturePhaseChanged, at.X, at.Y);
            }
        };
        auto over = [stands](IInspectable const &sender, xaml::DragEventArgs const &args) { stands(sender, args, false); };
        auto dropped = [stands](IInspectable const &sender, xaml::DragEventArgs const &args) { stands(sender, args, true); };
        target->entered = surface.DragEnter(winrt::auto_revoke, guarded("handling a part's DragEnter", over));
        target->over = surface.DragOver(winrt::auto_revoke, guarded("handling a part's DragOver", over));
        target->dropped = surface.Drop(winrt::auto_revoke, guarded("handling a part's Drop", dropped));
        partTargets[key] = std::move(target);
    } catch (...) {
        report("taking a surface's parts");
    }
}

extern "C" void stateui_winui_refuse_parts(StateUIObjectRef handle, bool refusing) {
    try {
        auto found = partTargets.find(winrt::get_abi(as<xaml::UIElement>(handle)));
        if (found != partTargets.end()) found->second->refused = refusing;
    } catch (...) {
        report("refusing a surface's parts");
    }
}

extern "C" void stateui_winui_part_owner(StateUIObjectRef part, StateUIObjectRef surface) {
    try {
        auto key = winrt::get_abi(as<xaml::UIElement>(part));
        if (!surface) {
            partOwners.erase(key);
            return;
        }
        partOwners[key] = winrt::make_weak(as<xaml::UIElement>(surface));
    } catch (...) {
        report("telling a part its surface");
    }
}

extern "C" bool stateui_winui_offers_part_move(StateUIObjectRef source, StateUIObjectRef target) {
    try {
        auto part = as<xaml::UIElement>(source);
        auto surface = as<xaml::UIElement>(target);
        return partTargets.contains(winrt::get_abi(surface)) && owns(surface, part)
            && partOperation(surface) == transfer::DataPackageOperation::Move;
    } catch (...) {
        report("reading the move offered for a private source");
        return false;
    }
}

extern "C" bool stateui_winui_refuses_parts(StateUIObjectRef handle) {
    try {
        return partOperation(as<xaml::UIElement>(handle)) == transfer::DataPackageOperation::None;
    } catch (...) {
        report("reading a surface's refusal");
        return false;
    }
}

extern "C" void stateui_winui_drag_read(StateUIObjectRef handle, bool *canDrag, bool *allowsDrop) {
    try {
        auto element = as<xaml::UIElement>(handle);
        *canDrag = element.CanDrag();
        *allowsDrop = element.AllowDrop();
    } catch (...) {
        report("reading a drag");
    }
}

extern "C" void stateui_winui_drop_from_elsewhere(int64_t view, char const *given, bool file) {
    try {
        transfer::DataPackage package;
        auto format = file ? transfer::StandardDataFormats::StorageItems() : transfer::StandardDataFormats::Text();
        package.SetDataProvider(format, [given = winrt::to_hstring(given), file](transfer::DataProviderRequest const &request) {
            std::thread([request, deferral = request.GetDeferral(), given, file] {
                winrt::init_apartment();
                guarded("dropping from elsewhere", [&] {
                    if (file) {
                        auto item = storage::StorageFile::GetFileFromPathAsync(given).get();
                        request.SetData(winrt::single_threaded_vector<storage::IStorageItem>({item}));
                    } else {
                        request.SetData(winrt::box_value(given));
                    }
                })();
                deferral.Complete();
            }).detach();
        });
        readDrop(package.GetView(), view, file, [] {
            // As XAML's own deferral does off the UI thread.
            auto queue = winrt::Microsoft::UI::Dispatching::DispatcherQueue::GetForCurrentThread();
            if (!queue) winrt::throw_hresult(RPC_E_WRONG_THREAD);
        });
    } catch (...) {
        report("dropping from elsewhere");
    }
}

extern "C" int32_t stateui_winui_drag_hangs() {
    try {
        return hangs;
    } catch (...) {
        report("counting the drags' handlers");
        return 0;
    }
}

extern "C" int32_t stateui_winui_drag_offers() {
    try {
        return static_cast<int32_t>(offered.size());
    } catch (...) {
        report("counting the drag offers");
        return 0;
    }
}
