// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

enum Room: Sendable {
    case phone, medium, wide
    static let widths = ByWidth(Self.phone).from(540, .medium).from(768, .wide)
    var wide: Bool { self == .wide }
    var small: Bool { self == .phone }
    var margin: Double { small ? 12 : 22 }
    var gap: Double { small ? 12 : 18 }
}

/// The public page is also the entry point for portable application tests.
public struct MainPage: View {
    @State private var model = Planner()
    @Environment(\.device) private var device
    @Environment(\.window) private var window
    @Environment(\.application) private var application

    /// Opens a fresh session with example trips.
    public init() {}

    /// The host decides when the trip list stands alongside the current trip.
    public var body: some View {
        let actions = TripActions(model: model, window: window, application: application)
        SidebarView {
            TripList(model: model)
                .onDropped(files: [TripActions.checklist], policy: .ignoreWhileRunning, actions.read)
        } detail: {
            TripPage(model: model)
        }
        .showsSidebar(model.$showingTrips)
        .sidebarOverlays(into: model.$overlays)
        .toolbar {
            Button {
                model.begin(.trip)
            } label: {
                Label("New trip", icon: .add)
            }
            .isEnabled(model.editor == nil).accessibilityIdentifier("trip.new")
            .keyboardShortcut("n", modifiers: [.primary, .shift])
            .placement(.sidebar).hidesWithSidebar(true)

            if model.editor != nil {
                ToolbarGroup {
                    Button {
                        model.editor = nil
                    } label: {
                        Label("Cancel", icon: .close)
                    }
                    .keyboardShortcut(.escape, modifiers: [])
                    .accessibilityIdentifier("cancel")
                    Button(action: model.save) {
                        Label("Save", icon: .checkmark)
                    }
                    .isEnabled(model.canSave).accessibilityIdentifier("save")
                }
            } else {
                SearchField(model.$search)
                    .isFocused(into: model.$searching)
                    .placeholder("Find an item")
                    .accessibilityIdentifier("search")
                ToolbarGroup {
                    if model.canUndo {
                        Button(action: model.undo) {
                            Label("Undo", icon: "undo.png")
                        }
                        .accessibilityIdentifier("undo")
                    }
                    Button {
                        model.begin(.item(nil))
                    } label: {
                        Label("Add item", icon: .add)
                    }
                    .keyboardShortcut("i", modifiers: [.primary, .shift])
                    .accessibilityIdentifier("item.new")
                }
                actions.menu
            }
        }
        .onCreated {
            window.title = "PackLight"
            if device.honors(WindowContract.width) { window.width = 1240 }
            if device.honors(WindowContract.height) { window.height = 860 }
        }
    }
}

private struct TripList: View {
    let model: Planner

    var body: some View {
        ScrollView {
            VStack {
                Text("My trips").font(.size(14).weight(.semibold))
                    .textColor(Paint.muted).padding(10)
                ForEach(model.trips, id: \.id) { trip in
                    let selected = trip.id == model.selection
                    Button(trip.name) {
                        model.choose(trip.id)
                    } content: {
                        HStack {
                            Image(selected ? "pin-active.png" : "pin.png")
                                .width(18).height(18).alignment(vertical: .center)
                            VStack {
                                Text(trip.name).textColor(selected ? Paint.accent : Paint.ink)
                                    .font(.size(15).weight(.semibold)).maximumLines(1)
                                Text("\(trip.packed.count) of \(trip.items.count) packed")
                                    .font(.size(12)).textColor(Paint.muted)
                            }.spacing(4).alignment(vertical: .center)
                            Spacer()
                        }.spacing(10).padding(horizontal: 10, vertical: 0)
                    }
                    .height(59).background(selected ? Paint.tint : Paint.clear)
                    .isEnabled(model.editor == nil)
                    .accessibilityIdentifier("trip.\(trip.id)")
                }
            }.spacing(5).padding(12)
        }
        .ignoresSafeArea(.all)
        .pageTitle("PackLight")
        .pageIcon("logo.png")
    }
}
