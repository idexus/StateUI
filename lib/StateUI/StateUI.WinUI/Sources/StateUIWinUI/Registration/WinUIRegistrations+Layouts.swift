// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension WinUIRegistrations {
    /// A layout made taking a press where it draws nothing, as every host's layout does until it lets input through.
    /// Design: docs/design/platforms/winui/input.md#a-layouts-empty-space
    private static func taking<View: WinUIView>(_ view: View) -> View {
        view.takeEmptySpace(true)
        return view
    }

    /// The stacks, the grid and the ZStack: the room a layout leaves around and between its children, and the box
    /// it paints.
    static func layouts(_ registry: Registry<WinUIView>) {
        // A split view takes its empty space as every layout does, or lets a press there through.
        // Design: docs/design/platforms/winui/input.md#a-layouts-empty-space
        registry.add(SplitViewContract.self, create: { _ in taking(WinUISplitView()) }) { split in
            split.applies(LayoutMembers.splitMembers) { view, _ in
                view.invalidateMeasurements()
            }
            split.applies(LayoutMembers.boxMembers) { view, values in applyBox(view, values) }
            split.property(LayoutElementContract.letsInputThrough) { view, lets in view.takeEmptySpace(!(lets ?? false)) }
            split.declares(SplitViewContract.resized)
        }
        registry.add(SplitDividerContract.self, create: { _ in WinUISplitDividerView() }) { divider in
            divider.property(SplitDividerContract.after) { view, _ in view.invalidateMeasurements() }
            divider.declares(SplitDividerContract.contextChanged)
        }

        registry.add(StackContract.self, create: { _ in taking(WinUIStackView(orientation: .vertical)) }) { stack in
            stack.property(LayoutElementContract.letsInputThrough) { view, lets in view.takeEmptySpace(!(lets ?? false)) }
            stack.applies(LayoutMembers.stackMembers) { view, values in
                view.orientation = values[StackContract.orientation] ?? .vertical
                view.spacing = values[StackElementContract.spacing] ?? 0
                view.lines = StackArithmetic.Lines(values)
                view.padding = values[PaddingElementContract.padding] ?? Insets(0)
            }
            stack.applies(LayoutMembers.boxMembers) { view, values in applyBox(view, values) }
        }

        // A spacer is a box of its own the stack's arithmetic sizes, drawn as a layout's box; a separator in a stack is
        // the theme's line.
        // Design: docs/design/host/layout.md#a-spacer
        registry.add(SpacerContract.self, create: { _ in WinUIZStackView() }) { space in
            space.applies(LayoutMembers.regionMembers) { view, values in applyBox(view, values) }
            space.realizesPreferredLengthsThroughItsStack()
        }
        registry.add(SeparatorContract.self, create: { _ in WinUISeparatorView.separator() })

        registry.add(GridContract.self, create: { _ in taking(WinUIGridView()) }) { grid in
            grid.property(LayoutElementContract.letsInputThrough) { view, lets in view.takeEmptySpace(!(lets ?? false)) }
            grid.declares(GridContract.insetCoveredChanged)
            grid.applies(
                GridContract.rows, GridContract.columns, GridContract.rowSpacing, GridContract.columnSpacing, GridContract.safeAreaInset,
                PaddingElementContract.padding) { view, values in
                view.rows = values[GridContract.rows] ?? []
                view.columns = values[GridContract.columns] ?? []
                view.rowSpacing = values[GridContract.rowSpacing] ?? 0
                view.columnSpacing = values[GridContract.columnSpacing] ?? 0
                view.padding = values[PaddingElementContract.padding] ?? Insets(0)
            }
            grid.applies(LayoutMembers.boxMembers) { view, values in applyBox(view, values) }
        }

        // An inset stands on the ZStack: its views where its chain's one operation puts them.
        // Design: docs/design/host/layout.md#an-inset-chain
        registry.add(SafeAreaInsetContract.self, create: { _ in taking(WinUIZStackView()) }) { _ in }

        registry.add(ZStackContract.self, create: { _ in taking(WinUIZStackView()) }) { layout in
            layout.property(LayoutElementContract.letsInputThrough) { view, lets in view.takeEmptySpace(!(lets ?? false)) }
            layout.property(ZStackContract.localDropScope) { view, scope in view.takeLocalValues(scope != nil) }
            layout.declares(ZStackContract.localDropUpdated)
            layout.property(ZStackContract.localDropRefused) { view, refused in
                view.refusesLocalValue = LocalDropAnswer.refuses(refused)
            }
            layout.property(PaddingElementContract.padding) { view, padding in view.padding = padding ?? Insets(0) }
            layout.applies(LayoutMembers.boxMembers) { view, values in applyBox(view, values) }
        }

        // A surface is a box of its own that holds nothing, drawn as a layout's box.
        // Design: docs/design/host/layout.md#a-surface
        registry.add(SurfaceContract.self, create: { _ in WinUIZStackView() }) { fill in
            fill.applies(LayoutMembers.regionMembers) { view, values in applyBox(view, values) }
        }

        // A custom layout stands on the ZStack: its children where its run of placements puts them.
        registry.add(LayoutContract.self, create: { _ in
            let layout = taking(WinUIZStackView())
            layout.isCustomLayout = true
            return layout
        }) { layout in
            layout.property(LayoutElementContract.letsInputThrough) { view, lets in view.takeEmptySpace(!(lets ?? false)) }
            layout.applies(LayoutMembers.boxMembers) { view, values in applyBox(view, values) }
        }

        // Where the user moves it is reported by the element, on the display's frames.
        // Design: docs/design/platforms/winui/layout.md#scrolling
        registry.add(ScrollViewContract.self, create: { _ in WinUIScrollView() }) { scroll in
            scroll.applies(
                ScrollViewContract.orientations, ScrollViewContract.verticalScrollIndicator,
                ScrollViewContract.horizontalScrollIndicator, ScrollViewContract.scrollOffset,
                PaddingElementContract.padding) { view, values in
                view.apply(
                    orientations: values[ScrollViewContract.orientations] ?? .vertical,
                    padding: values[PaddingElementContract.padding] ?? Insets(0),
                    verticalBar: values[ScrollViewContract.verticalScrollIndicator] ?? .automatic,
                    horizontalBar: values[ScrollViewContract.horizontalScrollIndicator] ?? .automatic,
                    offset: values.changed(ScrollViewContract.scrollOffset) ? values[ScrollViewContract.scrollOffset] : nil)
            }
            scroll.applies(
                BackgroundElementContract.background, BorderElementContract.shape, BorderElementContract.stroke,
                BorderElementContract.lineWidth) { view, values in
                // A scroller always cuts what it shows to its bounds; a shape cuts it to the shape.
                view.setBackground(HostMaterial(values[BackgroundElementContract.background]?.memberValue).painted)
                view.setOutline(
                    stroke: values[BorderElementContract.stroke]?.memberValue,
                    width: values[BorderElementContract.lineWidth],
                    shape: values[BorderElementContract.shape]?.memberValue,
                    clips: values[BorderElementContract.shape] != nil)
            }
            scroll.declares(ScrollViewContract.scrollStopped)
            scroll.applies(RefreshElementContract.isRefreshEnabled, RefreshElementContract.isRefreshing) { view, values in
                view.applyRefresh(values)
            }
            scroll.declares(RefreshElementContract.refreshRequested)
        }
    }


    private static func applyBox<Realized: ElementContract>(_ view: WinUILayoutView, _ values: ElementValues<Realized>) {
        // A blur's color stands in for the box's acrylic, its tint over it.
        view.setBackground(HostMaterial(values[BackgroundElementContract.background]?.memberValue).painted)
        view.setOutline(
            stroke: values[BorderElementContract.stroke]?.memberValue,
            width: values[BorderElementContract.lineWidth],
            shape: values[BorderElementContract.shape]?.memberValue,
            clips: values[LayoutElementContract.clipsContent] ?? false)
    }

}
